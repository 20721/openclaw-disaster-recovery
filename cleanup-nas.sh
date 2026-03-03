#!/bin/bash
# cleanup-nas.sh - NAS 备份清理脚本
# 保留策略：
#   - 日备份：保留最近 30 天
#   - 周备份：保留最近 12 周
#   - 月备份：保留最近 12 月

set -e

NAS_HOST="192.168.10.6"
NAS_USER="openclaw"
NAS_PASS="TqleHG"
NAS_DIR="/openclaw/OpenClaw_Main/disaster_recovery"

echo "=== NAS 备份清理 ==="
echo "时间：$(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# 获取当前日期
CURRENT_DATE=$(date +%Y-%m-%d)
CURRENT_WEEK=$(date +%Y-W%V)
CURRENT_MONTH=$(date +%Y-%m)

# ============== 清理日备份 ==============
echo "📅 清理日备份 (保留最近 30 天)..."

# 获取 NAS 上的日期文件夹
DAYS_TO_KEEP=30
CUTOFF_DATE=$(date -d "$DAYS_TO_KEEP days ago" +%Y-%m-%d)

lftp -u $NAS_USER,$NAS_PASS $NAS_HOST -e "
    cd $NAS_DIR/daily;
    ls -1 > /tmp/nas_daily_dirs.txt;
    bye
" 2>/dev/null

# 读取目录列表并清理
if [ -f /tmp/nas_daily_dirs.txt ]; then
    while read dir; do
        if [[ "$dir" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
            if [[ "$dir" < "$CUTOFF_DATE" ]]; then
                echo "  🗑️  删除：daily/$dir"
                lftp -u $NAS_USER,$NAS_PASS $NAS_HOST -e "
                    rm -r $NAS_DIR/daily/$dir;
                    bye
                " 2>/dev/null || true
            fi
        fi
    done < /tmp/nas_daily_dirs.txt
    rm -f /tmp/nas_daily_dirs.txt
fi

echo "  ✅ 日备份清理完成"

# ============== 清理周备份 ==============
echo ""
echo "📆 清理周备份 (保留最近 12 周)..."

WEEKS_TO_KEEP=12

lftp -u $NAS_USER,$NAS_PASS $NAS_HOST -e "
    cd $NAS_DIR/weekly;
    ls -1 > /tmp/nas_weekly_dirs.txt;
    bye
" 2>/dev/null || echo "  ⚠️  weekly 目录不存在"

if [ -f /tmp/nas_weekly_dirs.txt ]; then
    # 简单清理：保留最近 12 个
    WEEK_COUNT=$(wc -l < /tmp/nas_weekly_dirs.txt)
    if [ "$WEEK_COUNT" -gt "$WEEKS_TO_KEEP" ]; then
        echo "  📊 当前周备份数：$WEEK_COUNT"
        echo "  🗑️  需要删除：$((WEEK_COUNT - WEEKS_TO_KEEP)) 个"
        
        # 获取要删除的目录（最旧的）
        tail -n +$((WEEKS_TO_KEEP + 1)) /tmp/nas_weekly_dirs.txt | while read dir; do
            if [ -n "$dir" ]; then
                echo "  🗑️  删除：weekly/$dir"
                lftp -u $NAS_USER,$NAS_PASS $NAS_HOST -e "
                    rm -r $NAS_DIR/weekly/$dir;
                    bye
                " 2>/dev/null || true
            fi
        done
    fi
    rm -f /tmp/nas_weekly_dirs.txt
fi

echo "  ✅ 周备份清理完成"

# ============== 清理月备份 ==============
echo ""
echo "📆 清理月备份 (保留最近 12 月)..."

MONTHS_TO_KEEP=12

lftp -u $NAS_USER,$NAS_PASS $NAS_HOST -e "
    cd $NAS_DIR/monthly;
    ls -1 > /tmp/nas_monthly_dirs.txt;
    bye
" 2>/dev/null || echo "  ⚠️  monthly 目录不存在"

if [ -f /tmp/nas_monthly_dirs.txt ]; then
    # 简单清理：保留最近 12 个
    MONTH_COUNT=$(wc -l < /tmp/nas_monthly_dirs.txt)
    if [ "$MONTH_COUNT" -gt "$MONTHS_TO_KEEP" ]; then
        echo "  📊 当前月备份数：$MONTH_COUNT"
        echo "  🗑️  需要删除：$((MONTH_COUNT - MONTHS_TO_KEEP)) 个"
        
        # 获取要删除的目录（最旧的）
        tail -n +$((MONTHS_TO_KEEP + 1)) /tmp/nas_monthly_dirs.txt | while read dir; do
            if [ -n "$dir" ]; then
                echo "  🗑️  删除：monthly/$dir"
                lftp -u $NAS_USER,$NAS_PASS $NAS_HOST -e "
                    rm -r $NAS_DIR/monthly/$dir;
                    bye
                " 2>/dev/null || true
            fi
        done
    fi
    rm -f /tmp/nas_monthly_dirs.txt
fi

echo "  ✅ 月备份清理完成"

echo ""
echo "✅ NAS 清理完成"
