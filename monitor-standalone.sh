#!/bin/bash
# monitor-standalone.sh - 独立监控脚本（不依赖 Gateway）

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
NOTIFY_SCRIPT="$SCRIPT_DIR/notify.sh"
CONFIG_FILE="$SCRIPT_DIR/notify.conf"
LOG_FILE="$SCRIPT_DIR/monitor-standalone.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

check_gateway() {
    # 检查端口和进程
    ss -tlnp | grep -q ":18789 " && pgrep -f "openclaw-gateway" >/dev/null 2>&1
}

main() {
    if [ ! -f "$CONFIG_FILE" ]; then
        log "错误：配置文件不存在 $CONFIG_FILE"
        exit 1
    fi
    
    if [ ! -x "$NOTIFY_SCRIPT" ]; then
        log "错误：通知脚本不可执行"
        exit 1
    fi
    
    log "开始监控..."
    
    if ! check_gateway; then
        log "Gateway 异常，发送通知..."
        bash "$NOTIFY_SCRIPT" gateway_down
        log "通知已发送"
    else
        log "Gateway 正常"
    fi
}

main "$@"
