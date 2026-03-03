#!/bin/bash
# restore.sh - OpenClaw 完整灾难恢复脚本
# 支持全新系统一键恢复所有配置、技能、记忆和人格特征

set -e

# ============== 配置 ==============
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_FILE="$1"
RESTORE_LOG="$SCRIPT_DIR/restore_$(date +%Y%m%d_%H%M%S).log"

# ============== 日志函数 ==============
log() {
    local level="$1"
    local message="$2"
    local color=""
    case "$level" in
        "INFO") color="\033[0;34m" ;;
        "SUCCESS") color="\033[0;32m" ;;
        "ERROR") color="\033[0;31m" ;;
        "WARNING") color="\033[0;33m" ;;
        *) color="\033[0m" ;;
    esac
    echo -e "${color}[${level}] $(date '+%Y-%m-%d %H:%M:%S')${message}\033[0m" | tee -a "$RESTORE_LOG"
}

log_info() { log "INFO" " $1"; }
log_success() { log "SUCCESS" " $1"; }
log_error() { log "ERROR" " $1"; }
log_warning() { log "WARNING" " $1"; }

# ============== 阶段 0: 准备恢复环境 ==============
prepare_environment() {
    log_info "=== 阶段 0: 准备恢复环境 ==="
    
    # 检查参数
    if [ -z "$BACKUP_FILE" ]; then
        log_error "用法：$0 <备份文件路径>"
        log_error "示例：$0 /path/to/openclaw_backup_2026-03-03_211826.tar.gz"
        exit 1
    fi
    
    # 检查备份文件
    if [ ! -f "$BACKUP_FILE" ]; then
        log_error "❌ 备份文件不存在：$BACKUP_FILE"
        exit 1
    fi
    
    # 检查权限
    if [ ! -r "$BACKUP_FILE" ]; then
        log_error "❌ 备份文件不可读：$BACKUP_FILE"
        exit 1
    fi
    
    log_success "✅ 备份文件：$BACKUP_FILE"
    log_info "📝 恢复日志：$RESTORE_LOG"
}

# ============== 阶段 1: 系统准备 ==============
prepare_system() {
    log_info "=== 阶段 1: 系统准备 ==="
    
    # 1.1 检查系统环境
    log_info "检查系统环境..."
    if [[ $(lsb_release -is) != "Ubuntu" ]]; then
        log_warning "⚠️  检测到非 Ubuntu 系统，可能存在兼容性问题"
        read -p "是否继续？(y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
    
    # 1.2 开启 SSH 远程访问
    log_info "开启 SSH 远程访问..."
    if ! systemctl is-active --quiet ssh; then
        sudo apt install -y openssh-server
        sudo systemctl enable --now ssh
        sudo ufw allow 22/tcp
    fi
    log_success "✅ SSH 已启用"
    
    # 1.3 禁止系统休眠
    log_info "禁止系统休眠..."
    sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
    log_success "✅ 系统休眠已禁用"
    
    # 1.4 检查并更新系统
    log_info "更新系统..."
    sudo apt update
    sudo apt upgrade -y
    log_success "✅ 系统已更新"
    
    # 1.5 安装所需依赖
    log_info "安装依赖..."
    sudo apt install -y nodejs npm lftp rsync curl git
    log_success "✅ 依赖已安装"
}

# ============== 阶段 2: 部署 OpenClaw ==============
deploy_openclaw() {
    log_info "=== 阶段 2: 部署 OpenClaw ==="
    
    # 2.1 检查是否已安装 OpenClaw
    if command -v openclaw &> /dev/null; then
        log_success "✅ OpenClaw 已安装"
        # 2.5 停止 Gateway
        if systemctl is-active --quiet openclaw; then
            sudo systemctl stop openclaw
            log_info "Gateway 已停止"
        fi
    else
        # 2.2-2.3 执行官方安装
        log_info "安装 OpenClaw..."
        sudo npm install -g openclaw
        
        # 2.4 验证安装
        if command -v openclaw &> /dev/null; then
            log_success "✅ OpenClaw 安装成功"
        else
            log_error "❌ OpenClaw 安装失败"
            exit 1
        fi
        
        # 2.5 停止 Gateway (如果启动了)
        if systemctl is-active --quiet openclaw; then
            sudo systemctl stop openclaw
        fi
    fi
}

# ============== 阶段 3: 环境检查 ==============
check_environment() {
    log_info "=== 阶段 3: 环境检查 ==="
    
    # 3.1 检查备份文件完整性
    log_info "验证备份文件完整性..."
    if ! tar -tzf "$BACKUP_FILE" > /dev/null 2>&1; then
        log_error "❌ 备份文件损坏或格式错误"
        exit 1
    fi
    log_success "✅ 备份文件完整"
    
    # 3.2-3.4 检查目录结构并记录不匹配
    log_info "检查系统目录结构..."
    TEMP_DIR="/tmp/restore_check_$$"
    mkdir -p "$TEMP_DIR"
    tar -xzf "$BACKUP_FILE" -C "$TEMP_DIR" --exclude="memory-db" --exclude="skills" 2>/dev/null || true
    
    # 记录不匹配项
    MISMATCH_LOG="$SCRIPT_DIR/mismatch_$(date +%Y%m%d_%H%M%S).log"
    echo "=== 目录结构不匹配项 ===" > "$MISMATCH_LOG"
    
    # 检查用户目录
    BACKUP_USER=$(grep -o 'home/[^/]*/' "$TEMP_DIR/openclaw.json" 2>/dev/null | head -1 | cut -d'/' -f2)
    CURRENT_USER=$(whoami)
    if [ -n "$BACKUP_USER" ] && [ "$BACKUP_USER" != "$CURRENT_USER" ]; then
        echo "用户目录不匹配: $BACKUP_USER -> $CURRENT_USER" >> "$MISMATCH_LOG"
        log_warning "⚠️  用户目录不匹配: $BACKUP_USER -> $CURRENT_USER"
    fi
    
    rm -rf "$TEMP_DIR"
    log_success "✅ 环境检查完成"
}

# ============== 阶段 4: 执行恢复 ==============
perform_restore() {
    log_info "=== 阶段 4: 执行恢复 ==="
    
    TEMP_DIR="/tmp/restore_$$"
    mkdir -p "$TEMP_DIR"
    
    # 解压备份
    log_info "解压备份文件..."
    tar -xzf "$BACKUP_FILE" -C "$TEMP_DIR"
    
    # 4.1 恢复 OpenClaw 主配置
    log_info "恢复 OpenClaw 主配置..."
    mkdir -p ~/.openclaw
    cp "$TEMP_DIR/openclaw.json" ~/.openclaw/
    chmod 600 ~/.openclaw/openclaw.json
    
    # 4.2 恢复人格特征文件
    log_info "恢复人格特征文件..."
    mkdir -p ~/.openclaw/workspace
    for file in AGENTS.md USER.md SOUL.md IDENTITY.md TOOLS.md HEARTBEAT.md MEMORY.md TODO.md; do
        if [ -f "$TEMP_DIR/$file" ]; then
            cp "$TEMP_DIR/$file" ~/.openclaw/workspace/
        fi
    done
    
    # 4.3 恢复记忆系统
    log_info "恢复记忆系统..."
    if [ -d "$TEMP_DIR/memory" ]; then
        cp -r "$TEMP_DIR/memory" ~/.openclaw/workspace/
    fi
    if [ -d "$TEMP_DIR/memory-db" ]; then
        cp -r "$TEMP_DIR/memory-db" ~/.openclaw/workspace/
    fi
    
    # 4.4 恢复自定义技能
    log_info "恢复自定义技能..."
    if [ -d "$TEMP_DIR/skills" ]; then
        mkdir -p ~/.agents/skills
        cp -r "$TEMP_DIR/skills"/* ~/.agents/skills/ 2>/dev/null || true
    fi
    
    # 4.5 恢复凭证目录
    log_info "恢复凭证目录..."
    if [ -d "$TEMP_DIR/credentials" ]; then
        mkdir -p ~/.openclaw/credentials
        cp -r "$TEMP_DIR/credentials"/* ~/.openclaw/credentials/
        chmod 600 ~/.openclaw/credentials/*
    fi
    
    # 4.6 恢复插件配置
    log_info "恢复插件配置..."
    if [ -d "$TEMP_DIR/plugins" ]; then
        cp -r "$TEMP_DIR/plugins" ~/.openclaw/ 2>/dev/null || true
    fi
    
    # 4.7 恢复系统配置
    log_info "恢复系统配置..."
    if [ -d "$TEMP_DIR/systemd" ]; then
        sudo cp "$TEMP_DIR/systemd"/*.service /etc/systemd/system/ 2>/dev/null || true
        sudo systemctl daemon-reload
    fi
    if [ -f "$TEMP_DIR/crontab.txt" ]; then
        crontab "$TEMP_DIR/crontab.txt"
    fi
    
    # 4.8 恢复备份脚本自身
    log_info "恢复备份脚本..."
    if [ -d "$TEMP_DIR/backup_scripts" ]; then
        cp -r "$TEMP_DIR/backup_scripts"/* ~/.openclaw/workspace/backup/ 2>/dev/null || true
        chmod +x ~/.openclaw/workspace/backup/*.sh
    fi
    
    # 清理临时目录
    rm -rf "$TEMP_DIR"
    log_success "✅ 所有配置已恢复"
}

# ============== 阶段 5: 验证与配置 ==============
verify_and_configure() {
    log_info "=== 阶段 5: 验证与配置 ==="
    
    # 5.1-5.2 检查版本更新
    log_info "检查 OpenClaw 版本..."
    CURRENT_VERSION=$(openclaw --version 2>/dev/null | head -1)
    LATEST_VERSION=$(npm view openclaw version 2>/dev/null)
    
    if [ -n "$LATEST_VERSION" ] && [ "$CURRENT_VERSION" != "$LATEST_VERSION" ]; then
        log_warning "⚠️  发现新版本: $CURRENT_VERSION -> $LATEST_VERSION"
        read -p "是否立即更新？(y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            sudo npm install -g openclaw@$LATEST_VERSION
            log_success "✅ 已更新到 $LATEST_VERSION"
        fi
    else
        log_success "✅ 当前版本已是最新"
    fi
    
    # 5.3-5.4 检查启动项
    log_info "检查启动项状态..."
    if systemctl is-enabled --quiet openclaw; then
        log_success "✅ OpenClaw 服务已设置为开机自启"
    else
        read -p "是否启用 OpenClaw 开机自启？(Y/n): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Nn]$ ]]; then
            sudo systemctl enable openclaw
            log_success "✅ 已启用开机自启"
        fi
    fi
    
    # 5.5-5.6 询问是否启动 Gateway 和配置向导
    read -p "是否立即启动 Gateway？(Y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Nn]$ ]]; then
        sudo systemctl start openclaw
        log_success "✅ Gateway 已启动"
        
        read -p "是否运行初始配置向导？(y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            openclaw config
        fi
    fi
}

# ============== 阶段 6: 完成报告 ==============
generate_report() {
    log_info "=== 阶段 6: 完成报告 ==="
    
    REPORT_FILE="$SCRIPT_DIR/restore_report_$(date +%Y%m%d_%H%M%S).md"
    cat > "$REPORT_FILE" << EOF
# OpenClaw 恢复报告

**恢复时间**: $(date '+%Y-%m-%d %H:%M:%S')
**备份文件**: $BACKUP_FILE

## 恢复内容
- ✅ 人格特征文件：8 个
- ✅ 记忆文件：$(find ~/.openclaw/workspace/memory -name "*.md" 2>/dev/null | wc -l) 个
- ✅ 向量数据库：$(ls ~/.openclaw/workspace/memory-db/memories.lance/data/ 2>/dev/null | wc -l) 个文件
- ✅ 自定义技能：$(ls ~/.agents/skills/ 2>/dev/null | wc -l) 个目录
- ✅ 凭证文件：$(ls ~/.openclaw/credentials/ 2>/dev/null | wc -l) 个
- ✅ 系统配置：systemd + crontab

## 服务状态
- OpenClaw: $(systemctl is-active openclaw 2>/dev/null || echo "inactive")
- 开机自启: $(systemctl is-enabled openclaw 2>/dev/null || echo "disabled")

## 后续操作
1. 运行 \`openclaw status\` 检查状态
2. 运行 \`openclaw logs --follow\` 查看日志
3. 查看恢复日志：$RESTORE_LOG
EOF
    
    log_success "✅ 恢复报告已生成: $REPORT_FILE"
    
    # 6.2 发送通知（如果配置了）
    if [ -f "$SCRIPT_DIR/notify.conf" ]; then
        bash "$SCRIPT_DIR/notify.sh" send "✅ OpenClaw 恢复完成！系统已恢复正常运行。" 2>/dev/null || true
    fi
    
    # 6.3 提供后续操作指南
    log_info "后续操作指南:"
    log_info "  openclaw status          # 检查状态"
    log_info "  openclaw logs --follow   # 查看日志"
    log_info "  tail -f $RESTORE_LOG     # 查看恢复日志"
}

# ============== 主流程 ==============
main() {
    log_info "OpenClaw 灾难恢复系统 v2.0"
    log_info "开始完整恢复流程..."
    
    prepare_environment
    prepare_system
    deploy_openclaw
    check_environment
    perform_restore
    verify_and_configure
    generate_report
    
    log_success "✅ 恢复完成！系统已恢复正常运行。"
}

# ============== 错误处理 ==============
error_handler() {
    local exit_code=$?
    log_error "❌ 恢复过程中发生错误 (退出码: $exit_code)"
    log_error "查看日志获取详细信息：$RESTORE_LOG"
    exit $exit_code
}

trap error_handler ERR

# ============== 执行 ==============
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi