#!/bin/bash
# restore-config.sh - 从备份恢复配置（自动使用最新备份）

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_DIR="$HOME/.openclaw/workspace/backup/monitor/backups"
CONFIG_DIR="$HOME/.openclaw"
NOTIFY_SCRIPT="$SCRIPT_DIR/notify.sh"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }

# 恢复配置
restore_config() {
    local backup_file="$1"
    
    if [ ! -f "$backup_file" ]; then
        error "备份文件不存在：$backup_file"
        return 1
    fi
    
    log "从备份恢复配置..."
    log "  源文件：$(basename $backup_file)"
    log "  备份时间：$(stat -c %y $backup_file | cut -d. -f1)"
    log "  目标：$CONFIG_DIR/openclaw.json"
    
    # 备份当前配置
    if [ -f "$CONFIG_DIR/openclaw.json" ]; then
        cp "$CONFIG_DIR/openclaw.json" "$CONFIG_DIR/openclaw.json.bak.$(date +%Y%m%d_%H%M%S)"
        log "✅ 当前配置已备份（可回滚）"
    fi
    
    # 恢复配置
    cp "$backup_file" "$CONFIG_DIR/openclaw.json"
    
    # 验证 JSON 格式
    if python3 -c "import json; json.load(open('$CONFIG_DIR/openclaw.json'))" 2>/dev/null; then
        log "✅ 配置恢复成功！"
        log "  验证：JSON 格式正确"
        
        # 发送通知
        if [ -x "$NOTIFY_SCRIPT" ]; then
            bash "$NOTIFY_SCRIPT" send "✅ 配置已从备份恢复

源文件：$(basename $backup_file)
备份时间：$(stat -c %y $backup_file | cut -d. -f1)
验证：✅ JSON 格式正确

下一步：重启 Gateway
bash ~/.openclaw/workspace/backup/recover-gateway.sh

验证：
openclaw status"
        fi
        
        return 0
    else
        error "❌ 配置验证失败！"
        warn "正在回滚..."
        cp "$CONFIG_DIR/openclaw.json.bak."* "$CONFIG_DIR/openclaw.json" 2>/dev/null
        return 1
    fi
}

# 显示最近的备份
show_backups() {
    echo ""
    echo "=== 最近的备份 ==="
    ls -lt "$BACKUP_DIR"/*.json 2>/dev/null | head -10 | nl
    
    echo ""
    echo "输入序号选择备份（1=最新，q=手动选择，回车=使用最新）："
}

# 主逻辑
main() {
    echo "========================================="
    echo "      OpenClaw 配置恢复工具"
    echo "========================================="
    
    # 检查备份目录
    if [ ! -d "$BACKUP_DIR" ] || [ -z "$(ls -A $BACKUP_DIR/*.json 2>/dev/null)" ]; then
        error "没有找到备份文件"
        exit 1
    fi
    
    # 获取最新备份
    local latest_backup=$(ls -t "$BACKUP_DIR"/*.json | head -1)
    
    echo ""
    echo "最新备份："
    echo "  文件：$(basename $latest_backup)"
    echo "  时间：$(stat -c %y $latest_backup | cut -d. -f1)"
    echo "  大小：$(du -h $latest_backup | cut -f1)"
    
    # 确认恢复
    echo ""
    warn "是否从最新备份恢复配置？"
    read -p "(y=确认，n=选择其他，q=取消): " confirm
    
    case "$confirm" in
        y|Y)
            restore_config "$latest_backup"
            if [ $? -eq 0 ]; then
                echo ""
                log "✅ 配置恢复完成！"
                echo ""
                echo "下一步："
                echo "  1. 重启 Gateway: bash ~/.openclaw/workspace/backup/recover-gateway.sh"
                echo "  2. 验证状态：openclaw status"
            else
                echo ""
                error "❌ 配置恢复失败"
                exit 1
            fi
            ;;
        n|N)
            show_backups
            read -p "> " choice
            
            if [ "$choice" = "q" ]; then
                log "已取消"
                exit 0
            fi
            
            # 获取选择的备份文件
            local backup_file=$(ls -t "$BACKUP_DIR"/*.json | sed -n "${choice}p")
            
            if [ -z "$backup_file" ]; then
                error "无效选择：$choice"
                exit 1
            fi
            
            # 确认
            echo ""
            warn "确认恢复？"
            echo "  备份文件：$(basename $backup_file)"
            echo "  备份时间：$(stat -c %y $backup_file | cut -d. -f1)"
            read -p "  (y/n): " confirm2
            
            if [ "$confirm2" != "y" ]; then
                log "已取消"
                exit 0
            fi
            
            restore_config "$backup_file"
            ;;
        q|Q)
            log "已取消"
            exit 0
            ;;
        *)
            error "无效选择"
            exit 1
            ;;
    esac
}

main "$@"
