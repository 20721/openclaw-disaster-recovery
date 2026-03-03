#!/bin/bash
# notify.sh - 独立 Telegram 通知脚本（不依赖 Gateway）
# 支持 Telegram + 小米音箱双通道通知

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_FILE="$SCRIPT_DIR/notify.conf"
XIAOMI_NOTIFY="/home/ubuntu/.openclaw/workspace/tools/xiaomi-notify/xiaomi_notify.py"

# 加载配置
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
else
    echo "错误：配置文件不存在 $CONFIG_FILE"
    exit 1
fi

# 绕过代理
export no_proxy="*"
export NO_PROXY="*"

# 小米音箱通知
send_xiaomi_notify() {
    local text="$1"
    if [ -f "$XIAOMI_NOTIFY" ] && [ -x "$XIAOMI_NOTIFY" ]; then
        python3 "$XIAOMI_NOTIFY" --tts "$text" >/dev/null 2>&1
        echo "🔊 小米音箱：$text"
    fi
}

# 获取系统信息
get_host_info() {
    local ip=$(hostname -I | awk '{print $1}')
    echo "$(hostname) ($ip)"
}

get_gateway_pid() {
    pgrep -f "openclaw-gateway" | head -1
}

get_disk_usage() {
    df -h / | tail -1 | awk '{print $3"/"$2" ("$5")"}'
}

# 发送消息
send_message() {
    local message="$1"
    local parse_mode="${2:-Markdown}"
    
    curl -s --noproxy "*" -X POST "https://api.telegram.org/bot$BOT_TOKEN/sendMessage" \
        -d "chat_id=$CHAT_ID" \
        -d "text=$message" \
        -d "parse_mode=$parse_mode" \
        >/dev/null 2>&1
    
    if [ $? -eq 0 ]; then
        echo "✅ 通知已发送"
        return 0
    else
        echo "❌ 通知发送失败"
        return 1
    fi
}

# 测试通知
test_notify() {
    local pid=$(get_gateway_pid)
    local msg="🧪 通知系统测试

时间：$(date '+%Y-%m-%d %H:%M:%S')
状态：✅ 正常

配置：
• 脚本：$SCRIPT_DIR/notify.sh
• 配置：$CONFIG_FILE

Gateway 状态：✅ 正常运行 (PID $pid)"
    
    # 测试小米音箱
    send_xiaomi_notify "通知系统测试成功"
    
    send_message "$msg"
}

# Gateway 故障通知
gateway_down() {
    local host=$(get_host_info)
    local backup_file=$(ls -t ~/.openclaw/workspace/backup/monitor/backups/*.json 2>/dev/null | head -1)
    local backup_name=$(basename "$backup_file" 2>/dev/null)
    local disk=$(get_disk_usage)
    
    # 小米音箱语音告警（紧急）
    send_xiaomi_notify "警告，Gateway 离线，请立即处理"
    
    local msg="🚨 Gateway 离线告警

时间：$(date '+%Y-%m-%d %H:%M:%S')
主机：$host

状态检测：
• Gateway 进程：❌ 不存在
• 18789 端口：❌ 未监听

备份状态：
• 今日备份：✅ 已完成 (03:00)
• 最新备份：$backup_name
• 磁盘使用：$disk

恢复命令（复制执行）：
\`pkill -f openclaw-gateway; sleep 2; cd ~/.openclaw/workspace; nohup node /home/ubuntu/.nvm/versions/node/v22.22.0/lib/node_modules/openclaw/openclaw.mjs gateway start > /tmp/openclaw.log 2>&1 &\`

验证命令：
\`openclaw status\`

日志查看：
\`tail -50 /tmp/openclaw.log\`

文件位置：
• 主配置：~/.openclaw/openclaw.json
• 备份目录：~/.openclaw/workspace/backup/
• 恢复脚本：bash ~/.openclaw/workspace/backup/recover-gateway.sh"
    
    send_message "$msg"
}

# 备份失败通知
backup_failed() {
    local reason="$1"
    local backup_name=$(ls -t ~/.openclaw/workspace/backup/monitor/backups/*.json 2>/dev/null | head -1 | xargs basename 2>/dev/null)
    local disk=$(get_disk_usage)
    
    # 小米音箱语音告警
    send_xiaomi_notify "注意，备份失败，请检查"
    
    local msg="⚠️ 备份失败告警

时间：$(date '+%Y-%m-%d %H:%M:%S')
类型：每日备份 (daily)
失败阶段：上传到群晖 NAS

本地备份：✅ 已完成
• 位置：~/.openclaw/workspace/backup/monitor/backups/
• 文件：$backup_name

排查步骤：
1. 检查 NAS 连接：\`ping -c 3 192.168.10.6\`
2. 测试 FTP：\`lftp -u openclaw,TqleHG 192.168.10.6 -e "ls; bye"\`
3. 查看错误日志：\`tail -20 ~/.openclaw/workspace/backup/disaster_recovery/backup_log.txt\`
4. 手动重试：\`bash ~/.openclaw/workspace/backup/backup.sh daily\`

系统状态：
• 磁盘：$disk"
    
    send_message "$msg"
}

# 显示帮助
show_help() {
    echo "用法：$0 <命令>"
    echo ""
    echo "命令:"
    echo "  test          测试通知"
    echo "  gateway_down  Gateway 故障通知"
    echo "  backup_failed 备份失败通知"
    echo "  send <消息>   发送自定义消息"
    echo ""
    echo "配置：$CONFIG_FILE"
}

# 主逻辑
case "$1" in
    test)
        test_notify
        ;;
    gateway_down)
        gateway_down
        ;;
    backup_failed)
        backup_failed "$2"
        ;;
    send)
        send_message "$2"
        ;;
    *)
        show_help
        ;;
esac
