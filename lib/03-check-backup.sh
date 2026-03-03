#!/bin/bash
# 03-check-backup.sh - 备份检查函数库

source "$(dirname "$0")/00-environment.sh"

# ============== 备份文件检查 ==============

# 检查备份文件存在
check_backup_exists() {
    local backup_file="$1"
    
    if [ -z "$backup_file" ]; then
        log_error "未指定备份文件"
        return 1
    fi
    
    if [ ! -f "$backup_file" ]; then
        log_error "备份文件不存在：$backup_file"
        return 1
    fi
    
    log_success "备份文件存在：$backup_file"
    return 0
}

# 验证备份文件完整性
verify_backup_integrity() {
    local backup_file="$1"
    
    log_info "验证备份文件完整性..."
    
    # 检查是否为有效 tar.gz
    if ! tar -tzf "$backup_file" >/dev/null 2>&1; then
        log_error "备份文件损坏或格式错误"
        return 1
    fi
    
    log_success "备份文件格式有效"
    
    # 计算 MD5
    MD5=$(md5sum "$backup_file" | awk '{print $1}')
    log_info "MD5: $MD5"
    
    # 检查备份日志中的 MD5 (如果有)
    BACKUP_LOG="$HOME/.openclaw/workspace/backup/disaster_recovery/backup_log.txt"
    if [ -f "$BACKUP_LOG" ]; then
        LOGGED_MD5=$(grep "$backup_file" "$BACKUP_LOG" 2>/dev/null | tail -1 | cut -d'|' -f3)
        if [ -n "$LOGGED_MD5" ] && [ "$MD5" != "$LOGGED_MD5" ]; then
            log_warning "MD5 与日志记录不匹配"
            log_warning "记录：$LOGGED_MD5"
            log_warning "当前：$MD5"
        elif [ -n "$LOGGED_MD5" ]; then
            log_success "MD5 验证通过"
        fi
    fi
    
    # 显示备份内容统计
    FILE_COUNT=$(tar -tzf "$backup_file" | wc -l)
    log_info "备份包含 $FILE_COUNT 个文件/目录"
    
    return 0
}

# ============== 目录结构检查 ==============

# 检查系统目录结构
check_system_structure() {
    log_info "检查系统目录结构..."
    
    # 检测路径
    DETECTED_OPENCLAW="$HOME/.openclaw"
    DETECTED_WORKSPACE="$HOME/.openclaw/workspace"
    DETECTED_AGENTS="$HOME/.agents"
    
    log_info "检测到的路径:"
    log_info "  OpenClaw: $DETECTED_OPENCLAW"
    log_info "  Workspace: $DETECTED_WORKSPACE"
    log_info "  Agents: $DETECTED_AGENTS"
    
    # 创建必要目录
    mkdir -p "$DETECTED_OPENCLAW"
    mkdir -p "$DETECTED_WORKSPACE"
    mkdir -p "$DETECTED_AGENTS/skills"
    
    log_success "目录结构检查完成"
    return 0
}

# 解压备份到临时目录
extract_backup_to_temp() {
    local backup_file="$1"
    
    TEMP_DIR="/tmp/openclaw_restore_$$"
    
    log_info "解压备份到临时目录：$TEMP_DIR"
    
    mkdir -p "$TEMP_DIR"
    
    if ! tar -xzf "$backup_file" -C "$TEMP_DIR" 2>&1; then
        log_error "解压失败"
        return 1
    fi
    
    log_success "解压完成"
    return 0
}

# ============== 目录对比 ==============

# 对比备份与系统目录
compare_directories() {
    log_info "对比备份与系统目录..."
    
    MISMATCH_LOG="/tmp/restore_mismatch_$$.txt"
    
    # 检查关键文件
    echo "=== 目录对比报告 ===" > "$MISMATCH_LOG"
    echo "时间：$(date)" >> "$MISMATCH_LOG"
    echo "" >> "$MISMATCH_LOG"
    
    # 人格特征文件
    log_info "检查人格特征文件..."
    PERSONALITY_FILES=("SOUL.md" "USER.md" "AGENTS.md" "IDENTITY.md" "TOOLS.md" "HEARTBEAT.md" "MEMORY.md" "TODO.md")
    for f in "${PERSONALITY_FILES[@]}"; do
        if [ -f "$TEMP_DIR/$f" ]; then
            log_success "  $f - 存在"
        else
            log_warning "  $f - 缺失"
            echo "缺失：$f" >> "$MISMATCH_LOG"
        fi
    done
    
    # 技能目录
    log_info "检查技能目录..."
    if [ -d "$TEMP_DIR/skills" ]; then
        SKILL_COUNT=$(find "$TEMP_DIR/skills" -name "SKILL.md" 2>/dev/null | wc -l)
        log_success "  skills/ - 存在 ($SKILL_COUNT 个技能)"
    else
        log_warning "  skills/ - 缺失"
        echo "缺失：skills/" >> "$MISMATCH_LOG"
    fi
    
    # 记忆目录
    log_info "检查记忆目录..."
    if [ -d "$TEMP_DIR/memory" ]; then
        MEMORY_COUNT=$(find "$TEMP_DIR/memory" -name "*.md" 2>/dev/null | wc -l)
        log_success "  memory/ - 存在 ($MEMORY_COUNT 个文件)"
    else
        log_warning "  memory/ - 缺失"
        echo "缺失：memory/" >> "$MISMATCH_LOG"
    fi
    
    # 凭证目录
    log_info "检查凭证目录..."
    if [ -d "$TEMP_DIR/credentials" ]; then
        CRED_COUNT=$(find "$TEMP_DIR/credentials" -type f 2>/dev/null | wc -l)
        log_success "  credentials/ - 存在 ($CRED_COUNT 个文件)"
    else
        log_warning "  credentials/ - 缺失"
        echo "缺失：credentials/" >> "$MISMATCH_LOG"
    fi
    
    echo "" >> "$MISMATCH_LOG"
    echo "对比完成" >> "$MISMATCH_LOG"
    
    log_success "目录对比完成"
    return 0
}

# 调整配置路径
adjust_configurations() {
    log_info "检查是否需要调整配置..."
    
    # 读取备份中的路径信息 (如果有)
    # 这里可以扩展为自动替换路径
    
    log_info "配置调整：暂无需要"
    return 0
}

# ============== 主函数 ==============

# 备份检查主流程
check_backup() {
    local backup_file="$1"
    
    log_info "=== 备份检查 ==="
    
    # 检查备份文件
    check_backup_exists "$backup_file" || return 1
    
    # 验证完整性
    verify_backup_integrity "$backup_file" || return 1
    
    # 解压到临时目录
    extract_backup_to_temp "$backup_file" || return 1
    
    # 检查系统目录
    check_system_structure || return 1
    
    # 对比目录
    compare_directories || true
    
    # 调整配置
    adjust_configurations || true
    
    log_success "备份检查完成"
    return 0
}
