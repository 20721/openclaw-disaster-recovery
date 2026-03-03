#!/bin/bash
# 04-restore-config.sh - 配置恢复函数库

source "$(dirname "$0")/00-environment.sh"

# ============== 恢复函数 ==============

# 恢复 OpenClaw 主配置
restore_openclaw_config() {
    log_info "恢复 OpenClaw 主配置..."
    
    if [ -f "$TEMP_DIR/openclaw.json" ]; then
        cp "$TEMP_DIR/openclaw.json" "$OPENCLAW_DIR/"
        chmod 600 "$OPENCLAW_DIR/openclaw.json"
        log_success "openclaw.json 已恢复"
    else
        log_warning "openclaw.json 不存在"
    fi
    
    return 0
}

# 恢复人格特征文件
restore_personality_files() {
    log_info "恢复人格特征文件..."
    
    PERSONALITY_FILES=(
        "SOUL.md" "USER.md" "AGENTS.md" "IDENTITY.md"
        "TOOLS.md" "HEARTBEAT.md" "MEMORY.md" "TODO.md"
    )
    
    RESTORED=0
    for f in "${PERSONALITY_FILES[@]}"; do
        if [ -f "$TEMP_DIR/$f" ]; then
            cp "$TEMP_DIR/$f" "$WORKSPACE_DIR/"
            ((RESTORED++))
            log_success "  $f"
        fi
    done
    
    log_success "人格特征文件已恢复 ($RESTORED/$((${#PERSONALITY_FILES[@]})) 个)"
    return 0
}

# 恢复记忆系统
restore_memory_system() {
    log_info "恢复记忆系统..."
    
    # 恢复记忆文件
    if [ -d "$TEMP_DIR/memory" ]; then
        rsync -av "$TEMP_DIR/memory/" "$WORKSPACE_DIR/memory/" >/dev/null 2>&1
        MEMORY_COUNT=$(find "$WORKSPACE_DIR/memory" -name "*.md" 2>/dev/null | wc -l)
        log_success "记忆文件已恢复 ($MEMORY_COUNT 个)"
    else
        log_warning "记忆目录不存在"
    fi
    
    # 恢复向量数据库
    if [ -d "$TEMP_DIR/memory-db" ]; then
        rsync -av "$TEMP_DIR/memory-db/" "$WORKSPACE_DIR/memory-db/" >/dev/null 2>&1
        log_success "向量数据库已恢复"
    else
        log_warning "向量数据库不存在"
    fi
    
    return 0
}

# 恢复自定义技能
restore_skills() {
    log_info "恢复自定义技能..."
    
    if [ -d "$TEMP_DIR/skills" ]; then
        mkdir -p "$AGENTS_DIR/skills"
        rsync -av "$TEMP_DIR/skills/" "$AGENTS_DIR/skills/" >/dev/null 2>&1
        SKILL_COUNT=$(find "$AGENTS_DIR/skills" -name "SKILL.md" 2>/dev/null | wc -l)
        log_success "技能已恢复 ($SKILL_COUNT 个)"
    else
        log_warning "技能目录不存在"
    fi
    
    return 0
}

# 恢复凭证目录
restore_credentials() {
    log_info "恢复凭证目录..."
    
    if [ -d "$TEMP_DIR/credentials" ]; then
        mkdir -p "$OPENCLAW_DIR/credentials"
        rsync -av "$TEMP_DIR/credentials/" "$OPENCLAW_DIR/credentials/" >/dev/null 2>&1
        chmod 600 "$OPENCLAW_DIR/credentials/"* 2>/dev/null || true
        CRED_COUNT=$(find "$OPENCLAW_DIR/credentials" -type f 2>/dev/null | wc -l)
        log_success "凭证已恢复 ($CRED_COUNT 个文件)"
    else
        log_warning "凭证目录不存在"
    fi
    
    return 0
}

# 恢复插件配置
restore_plugins() {
    log_info "恢复插件配置..."
    
    if [ -d "$TEMP_DIR/plugins" ]; then
        rsync -av "$TEMP_DIR/plugins/" "$OPENCLAW_DIR/plugins/" >/dev/null 2>&1
        log_success "插件配置已恢复"
    else
        log_info "插件配置不存在 (可选)"
    fi
    
    return 0
}

# 恢复系统配置
restore_system_config() {
    log_info "恢复系统配置..."
    
    # systemd 服务
    if [ -d "$TEMP_DIR/systemd" ]; then
        for service in "$TEMP_DIR/systemd/"*.service; do
            if [ -f "$service" ]; then
                cp "$service" /etc/systemd/system/
                log_success "  服务：$(basename "$service")"
            fi
        done
        
        # 重新加载 systemd
        systemctl daemon-reload
        log_success "systemd 服务已恢复"
    else
        log_info "systemd 服务配置不存在"
    fi
    
    # crontab
    if [ -f "$TEMP_DIR/crontab.txt" ]; then
        crontab "$TEMP_DIR/crontab.txt"
        log_success "crontab 已恢复"
    else
        log_info "crontab 配置不存在"
    fi
    
    return 0
}

# 恢复备份脚本自身
restore_backup_scripts() {
    log_info "恢复备份脚本..."
    
    if [ -d "$TEMP_DIR/backup_scripts" ]; then
        mkdir -p "$WORKSPACE_DIR/backup"
        rsync -av --exclude='*.log' "$TEMP_DIR/backup_scripts/" "$WORKSPACE_DIR/backup/" >/dev/null 2>&1
        chmod +x "$WORKSPACE_DIR/backup/"*.sh 2>/dev/null || true
        log_success "备份脚本已恢复"
    else
        log_info "备份脚本不存在"
    fi
    
    return 0
}

# ============== 主函数 ==============

# 执行恢复主流程
perform_restore() {
    log_info "=== 执行恢复 ==="
    
    restore_openclaw_config || true
    restore_personality_files || true
    restore_memory_system || true
    restore_skills || true
    restore_credentials || true
    restore_plugins || true
    restore_system_config || true
    restore_backup_scripts || true
    
    log_success "恢复执行完成"
    return 0
}
