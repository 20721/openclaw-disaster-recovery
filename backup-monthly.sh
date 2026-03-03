#!/bin/bash
# backup-monthly.sh - 月备份脚本
# 每月 1 日执行，备份到 NAS 的 /monthly/ 目录

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_SCRIPT="$SCRIPT_DIR/backup.sh"

DATE=$(date +%Y-%m-%d)
DAY=$(date +%d)

echo "=== 月备份检查 ==="
echo "日期：$DATE"
echo "日：$DAY"
echo ""

# 只在每月 1 日执行
if [ "$DAY" -eq "01" ]; then
    echo "📅 今天是 1 日，执行月备份..."
    
    # 调用主备份脚本，使用 monthly 类型
    bash "$BACKUP_SCRIPT" monthly
    
    echo ""
    echo "✅ 月备份完成"
else
    echo "⏭️  跳过（非 1 日）"
fi
