#!/bin/bash
# recover-gateway.sh - Gateway 手动恢复脚本
# 用法：bash recover-gateway.sh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
NOTIFY_SCRIPT="$SCRIPT_DIR/notify.sh"
LOG_FILE="$SCRIPT_DIR/recovery.log"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() {
    echo -e "${GREEN}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

warn() {
    echo -e "${YELLOW}[WARN]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

# 检查 Gateway 状态
check_gateway() {
    ss -tlnp | grep -q ":18789 " && pgrep -f "openclaw-gateway" >/dev/null 2>&1
}

# 恢复 Gateway
recover_gateway() {
    log "=== 开始恢复 Gateway ==="
    
    # 步骤 1: 停止旧进程
    log "步骤 1: 停止旧进程..."
    pkill -f "openclaw-gateway" 2>/dev/null
    sleep 2
    
    if pgrep -f "openclaw-gateway" >/dev/null 2>&1; then
        error "❌ 无法停止旧进程，请手动检查"
        return 1
    fi
    log "✅ 旧进程已停止"
    
    # 步骤 2: 启动新进程
    log "步骤 2: 启动 Gateway..."
    cd ~/.openclaw/workspace
    nohup node /home/ubuntu/.nvm/versions/node/v22.22.0/lib/node_modules/openclaw/openclaw.mjs gateway start > /tmp/openclaw.log 2>&1 &
    sleep 3
    
    # 步骤 3: 验证
    log "步骤 3: 验证恢复..."
    if check_gateway; then
        log "✅ Gateway 恢复成功！"
        log "  - 进程 ID: $(pgrep -f openclaw-gateway)"
        log "  - 端口：18789"
        log "  - Dashboard: http://192.168.10.30:18789/"
        
        # 发送成功通知
        if [ -x "$NOTIFY_SCRIPT" ]; then
            bash "$NOTIFY_SCRIPT" send "✅ Gateway 恢复成功

时间：$(date '+%Y-%m-%d %H:%M:%S')
进程：PID $(pgrep -f openclaw-gateway)
端口：18789 ✅

Dashboard: http://192.168.10.30:18789/

验证：
openclaw status"
        fi
        
        return 0
    else
        error "❌ Gateway 启动失败"
        warn "查看日志：tail -50 /tmp/openclaw.log"
        
        # 发送失败通知
        if [ -x "$NOTIFY_SCRIPT" ]; then
            bash "$NOTIFY_SCRIPT" send "❌ Gateway 恢复失败

时间：$(date '+%Y-%m-%d %H:%M:%S')

检查日志：
tail -50 /tmp/openclaw.log

手动恢复：
bash ~/.openclaw/workspace/backup/recover-gateway.sh"
        fi
        
        return 1
    fi
}

# 显示状态
show_status() {
    echo ""
    echo "=== Gateway 当前状态 ==="
    
    if check_gateway; then
        echo -e "${GREEN}● 运行中${NC}"
        echo "  进程 ID: $(pgrep -f openclaw-gateway)"
        echo "  端口：18789"
    else
        echo -e "${RED}● 已离线${NC}"
    fi
    
    echo ""
    echo "=== 最近备份 ==="
    ls -lt ~/.openclaw/workspace/backup/monitor/backups/*.json 2>/dev/null | head -3
    
    echo ""
    echo "=== 备份日志（最近 3 条） ==="
    tail -3 ~/.openclaw/workspace/backup/disaster_recovery/backup_log.txt 2>/dev/null
}

# 显示帮助
show_help() {
    echo "用法：$0 [命令]"
    echo ""
    echo "命令:"
    echo "  recover        恢复 Gateway（默认）"
    echo "  status         显示状态"
    echo "  restore-config 从备份恢复配置"
    echo "  help           显示帮助"
    echo ""
    echo "示例:"
    echo "  $0                    # 恢复 Gateway"
    echo "  $0 status             # 查看状态"
    echo "  $0 restore-config     # 从备份恢复配置"
}

# 主逻辑
case "${1:-recover}" in
    recover)
        if check_gateway; then
            warn "Gateway 正在运行，需要重启吗？"
            read -p "确认重启？(y/n): " confirm
            if [ "$confirm" != "y" ]; then
                log "已取消"
                exit 0
            fi
        fi
        recover_gateway
        ;;
    status)
        show_status
        ;;
    restore-config)
        if [ -x "$SCRIPT_DIR/restore-config.sh" ]; then
            bash "$SCRIPT_DIR/restore-config.sh"
        else
            error "恢复脚本不存在"
        fi
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        error "未知命令：$1"
        show_help
        exit 1
        ;;
esac
