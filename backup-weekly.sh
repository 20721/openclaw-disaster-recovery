#!/bin/bash
# backup-weekly.sh - 周备份脚本
# 每周日执行，备份到 NAS 的 /weekly/ 目录

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_SCRIPT="$SCRIPT_DIR/backup.sh"

DATE=$(date +%Y-%m-%d)
WEEK=$(date +%Y-W%V)
WEEK_DAY=$(date +%u)  # 1=周一，7=周日

echo "=== 周备份检查 ==="
echo "日期：$DATE"
echo "周：$WEEK"
echo "星期：$WEEK_DAY (7=周日)"
echo ""

# 只在周日执行
if [ "$WEEK_DAY" -eq 7 ]; then
    echo "📅 今天是周日，执行周备份..."
    
    # 调用主备份脚本，使用 weekly 类型
    bash "$BACKUP_SCRIPT" weekly
    
    echo ""
    echo "✅ 周备份完成"
else
    echo "⏭️  跳过（非周日）"
fi
