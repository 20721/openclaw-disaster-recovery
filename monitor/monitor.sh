#!/bin/bash
# monitor.sh - 主监控脚本（优化版）
# 只在配置真正变化时备份，避免冗余

export no_proxy="*"
export NO_PROXY="*"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_SCRIPT="$SCRIPT_DIR/../backup.sh"
NOTIFY_SCRIPT="$SCRIPT_DIR/../notify.sh"

# 配置路径
BACKUP_DIR="$HOME/.openclaw/workspace/backup/monitor/backups"
CONFIG_DIR="$HOME/.openclaw"
STATE_FILE="$SCRIPT_DIR/.last_backup_md5"

LOG_FILE="$SCRIPT_DIR/monitor.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 检查 Gateway 状态
check_gateway() {
    ss -tlnp | grep -q ":18789 " && pgrep -f "openclaw-gateway" >/dev/null
}

# 检查配置是否真正变化
check_config_changed() {
    local config_file="$CONFIG_DIR/openclaw.json"
    
    if [ ! -f "$config_file" ]; then
        log "错误：配置文件不存在"
        return 1
    fi
    
    # 计算当前配置 MD5
    local current_md5=$(md5sum "$config_file" | cut -d' ' -f1)
    
    # 读取上次备份的 MD5
    local last_md5=""
    if [ -f "$STATE_FILE" ]; then
        last_md5=$(cat "$STATE_FILE")
    fi
    
    # 比较 MD5
    if [ "$current_md5" != "$last_md5" ]; then
        log "配置已变化 (MD5: ${current_md5:0:8}...)"
        # 保存新的 MD5
        echo "$current_md5" > "$STATE_FILE"
        return 0
    else
        log "配置无变化"
        return 1
    fi
}

# 检查配置变化（不更新状态文件，仅检测）
check_config_changed_silent() {
    local config_file="$CONFIG_DIR/openclaw.json"
    local current_md5=$(md5sum "$config_file" | cut -d' ' -f1)
    local last_md5=""
    
    if [ -f "$STATE_FILE" ]; then
        last_md5=$(cat "$STATE_FILE")
    fi
    
    [ "$current_md5" != "$last_md5" ]
}

main() {
    log "开始监控..."
    
    # 检查 Gateway
    if ! check_gateway; then
        log "🚨 Gateway 异常，发送恢复指南..."
        if [ -x "$NOTIFY_SCRIPT" ]; then
            bash "$NOTIFY_SCRIPT" gateway_down
            log "✅ 已发送恢复指南到 Telegram + 小米音箱"
        else
            log "❌ 错误：通知脚本不可用"
        fi
        return 1
    fi
    
    # 检查配置变化（只在真正变化时备份）
    if check_config_changed; then
        log "📦 配置变化，触发本地备份..."
        if [ -x "$BACKUP_SCRIPT" ]; then
            bash "$BACKUP_SCRIPT" local
            log "✅ 本地备份完成"
        else
            log "❌ 错误：备份脚本不可用"
        fi
    else
        log "✅ 一切正常"
    fi
}

main "$@"
