#!/bin/bash
# OpenClaw 灾备备份脚本 v2.0
# 支持：完整备份、失败重试、双通道通知、备份验证

set -e

BACKUP_TYPE=${1:-daily}
DATE=$(date +%Y-%m-%d)
TIME=$(date +%H%M%S)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
NOTIFY_SCRIPT="$SCRIPT_DIR/notify.sh"

NAS_DIR="/openclaw/OpenClaw_Main/disaster_recovery"
LOCAL_TMP="/tmp/openclaw_backup_$$"
LOCAL_BACKUP_DIR="$SCRIPT_DIR/monitor/backups"
LOCAL_FULL_BACKUP_DIR="$SCRIPT_DIR/local_daily"

# 配置路径
OPENCLAW_DIR="$HOME/.openclaw"
WORKSPACE_DIR="$OPENCLAW_DIR/workspace"
AGENTS_DIR="$HOME/.agents"

# 备份日志
BACKUP_LOG="$SCRIPT_DIR/disaster_recovery/backup_log.txt"

# 重试配置
MAX_RETRY=3
RETRY_DELAY=60

echo "=== OpenClaw 灾备备份 v2.0 ==="
echo "类型：$BACKUP_TYPE, 时间：$DATE $TIME"
echo ""

# 创建目录
mkdir -p "$LOCAL_TMP/memory"
mkdir -p "$LOCAL_TMP/credentials"
mkdir -p "$LOCAL_TMP/skills"
mkdir -p "$LOCAL_TMP/plugins"
mkdir -p "$LOCAL_TMP/systemd"
mkdir -p "$LOCAL_BACKUP_DIR"
mkdir -p "$LOCAL_FULL_BACKUP_DIR"

cd "$OPENCLAW_DIR"

# ============== 1. 核心配置文件 ==============
echo "📋 备份核心配置..."
cp openclaw.json "$LOCAL_TMP/" 2>/dev/null || true
cp openclaw.json "$LOCAL_BACKUP_DIR/openclaw-${DATE}-${TIME}.json" 2>/dev/null || true

# 凭证目录（完整备份）
if [ -d "credentials" ]; then
    cp -r credentials/* "$LOCAL_TMP/credentials/" 2>/dev/null || true
    echo "  ✅ credentials/ (${#files[@]} 文件)"
fi

# ============== 2. 人格特征文件 ==============
echo "🧠 备份人格特征文件..."
cd "$WORKSPACE_DIR"
PERSONALITY_FILES=(
    "SOUL.md"
    "USER.md"
    "AGENTS.md"
    "IDENTITY.md"
    "TOOLS.md"
    "HEARTBEAT.md"
    "MEMORY.md"
    "TODO.md"
    "BOOTSTRAP.md"
)

for f in "${PERSONALITY_FILES[@]}"; do
    if [ -f "$f" ]; then
        cp "$f" "$LOCAL_TMP/" 2>/dev/null && echo "  ✅ $f" || true
    fi
done

# ============== 3. 记忆文件 ==============
echo "📚 备份记忆文件..."
if [ -d "memory" ]; then
    # 备份所有记忆文件（不再限制 20 个）
    find memory -name "*.md" -type f 2>/dev/null | while read md_file; do
        cp "$md_file" "$LOCAL_TMP/memory/" 2>/dev/null || true
    done
    md_count=$(find "$LOCAL_TMP/memory" -name "*.md" -type f 2>/dev/null | wc -l)
    echo "  ✅ memory/ ($md_count 文件)"
fi

# 记忆数据库（向量数据库）
if [ -d "memory-db" ]; then
    cp -r memory-db "$LOCAL_TMP/" 2>/dev/null || true
    echo "  ✅ memory-db/ (向量数据库)"
fi

# ============== 4. 自定义技能 ==============
echo "🛠️  备份自定义技能..."
if [ -d "$AGENTS_DIR/skills" ]; then
    # 备份所有技能（排除 .git 目录）
    rsync -av --exclude='.git' "$AGENTS_DIR/skills/" "$LOCAL_TMP/skills/" 2>/dev/null || \
    cp -r "$AGENTS_DIR/skills/"* "$LOCAL_TMP/skills/" 2>/dev/null || true
    skill_count=$(find "$LOCAL_TMP/skills" -name "*.md" -type f 2>/dev/null | wc -l)
    echo "  ✅ skills/ ($skill_count 文件)"
fi

# ============== 5. 插件配置 ==============
echo "🔌 备份插件配置..."
if [ -d "$OPENCLAW_DIR/plugins" ]; then
    cp -r "$OPENCLAW_DIR/plugins/" "$LOCAL_TMP/plugins/" 2>/dev/null || true
    echo "  ✅ plugins/"
fi

# ============== 6. 系统配置 ==============
echo "⚙️  备份系统配置..."

# systemd 服务
SYSTEMD_SERVICES=(
    "openclaw.service"
    "xiaomi-notify.service"
)
for svc in "${SYSTEMD_SERVICES[@]}"; do
    if [ -f "/etc/systemd/system/$svc" ]; then
        cp "/etc/systemd/system/$svc" "$LOCAL_TMP/systemd/" 2>/dev/null || true
        echo "  ✅ $svc"
    fi
done

# crontab 配置
crontab -l > "$LOCAL_TMP/crontab.txt" 2>/dev/null && echo "  ✅ crontab" || true

# 网络配置
{
    echo "# 网络配置 - $DATE $TIME"
    echo "HOSTNAME=$(hostname)"
    echo "IP=$(hostname -I | awk '{print $1}')"
    echo "GATEWAY=$(ip route | grep default | awk '{print $3}')"
    echo "DNS=$(cat /etc/resolv.conf | grep nameserver | awk '{print $2}' | tr '\n' ' ')"
} > "$LOCAL_TMP/network.txt" 2>/dev/null && echo "  ✅ network.txt" || true

# ============== 7. 备份脚本自身 ==============
echo "📜 备份备份脚本..."
if [ -d "$SCRIPT_DIR" ]; then
    # 排除临时文件和大文件
    rsync -av --exclude='*.log' --exclude='backups/*' --exclude='local_daily/*' \
        "$SCRIPT_DIR/" "$LOCAL_TMP/backup_scripts/" 2>/dev/null || \
    cp -r "$SCRIPT_DIR"/* "$LOCAL_TMP/backup_scripts/" 2>/dev/null || true
    echo "  ✅ backup_scripts/"
fi

# ============== 8. 打包 ==============
echo ""
echo "📦 打包备份..."
cd "$LOCAL_TMP"
BACKUP_FILE="openclaw_backup_${DATE}_${TIME}.tar.gz"
tar -czf "$BACKUP_FILE" ./* 2>/dev/null

BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
MD5=$(md5sum "$BACKUP_FILE" | awk '{print $1}')

echo "  ✅ 备份包：$BACKUP_FILE"
echo "  📊 大小：$BACKUP_SIZE"
echo "  🔐 MD5: $MD5"

# ============== 9. 备份验证 ==============
echo ""
echo "🔍 验证备份包..."
if tar -tzf "$BACKUP_FILE" >/dev/null 2>&1; then
    echo "  ✅ 备份包完整性验证通过"
else
    echo "  ❌ 备份包损坏！"
    if [ -x "$NOTIFY_SCRIPT" ]; then
        bash "$NOTIFY_SCRIPT" send "❌ 备份验证失败：$BACKUP_FILE 损坏"
    fi
    rm -rf "$LOCAL_TMP"
    exit 1
fi

# ============== 10. 清理本地旧备份 ==============
# 保留最近 10 个配置备份
ls -t "$LOCAL_BACKUP_DIR"/openclaw-*.json 2>/dev/null | tail -n +11 | xargs rm -f 2>/dev/null || true

# 保留最近 7 个完整备份
ls -t "$LOCAL_FULL_BACKUP_DIR"/openclaw_backup_*.tar.gz 2>/dev/null | tail -n +8 | xargs rm -f 2>/dev/null || true

# 保留最近 1 个本地完整备份
cp "$BACKUP_FILE" "$LOCAL_FULL_BACKUP_DIR/" 2>/dev/null || true
ls -t "$LOCAL_FULL_BACKUP_DIR"/openclaw_backup_*.tar.gz 2>/dev/null | tail -n +2 | xargs rm -f 2>/dev/null || true

# ============== 11. 上传到 NAS ==============
UPLOAD_SUCCESS=false

if [ "$BACKUP_TYPE" = "daily" ]; then
    echo ""
    echo "☁️  上传到群晖 NAS..."
    
    retry=0
    while [ $retry -lt $MAX_RETRY ]; do
        echo "  尝试 $((retry+1))/$MAX_RETRY..."
        
        lftp -u openclaw,TqleHG 192.168.10.6 -e "
            set ftp:ssl-allow no;
            mkdir -p $NAS_DIR/$BACKUP_TYPE/$DATE;
            cd $NAS_DIR/$BACKUP_TYPE/$DATE;
            put $LOCAL_TMP/$BACKUP_FILE;
            bye
        " 2>&1
        
        if [ $? -eq 0 ]; then
            echo "  ✅ 上传成功"
            UPLOAD_SUCCESS=true
            break
        else
            echo "  ⚠️  上传失败，${RETRY_DELAY}秒后重试..."
            retry=$((retry+1))
            sleep $RETRY_DELAY
        fi
    done
    
    # 记录日志
    if [ "$UPLOAD_SUCCESS" = true ]; then
        echo "$DATE $TIME|$BACKUP_TYPE|${MD5}|${BACKUP_SIZE}|成功" >> "$BACKUP_LOG"
        echo ""
        echo "✅ 备份完成 (NAS + 本地)"
    else
        echo "$DATE $TIME|$BACKUP_TYPE|${MD5}|${BACKUP_SIZE}|失败 (重试$MAX_RETRY 次)" >> "$BACKUP_LOG"
        echo ""
        echo "❌ 上传失败 (重试$MAX_RETRY 次)"
        
        # 发送失败通知
        if [ -x "$NOTIFY_SCRIPT" ]; then
            bash "$NOTIFY_SCRIPT" backup_failed "重试$MAX_RETRY 次仍失败，本地备份已保存"
        fi
        
        rm -rf "$LOCAL_TMP"
        exit 1
    fi
else
    # local 模式
    cp "$BACKUP_FILE" "$LOCAL_FULL_BACKUP_DIR/" 2>/dev/null || true
    echo ""
    echo "✅ 本地备份完成：$LOCAL_FULL_BACKUP_DIR/$BACKUP_FILE"
    echo "$DATE $TIME|$BACKUP_TYPE|${MD5}|${BACKUP_SIZE}|本地成功" >> "$BACKUP_LOG"
fi

# ============== 12. 清理 ==============
rm -rf "$LOCAL_TMP"

echo ""
echo "📍 备份位置:"
echo "  • NAS: /openclaw/OpenClaw_Main/disaster_recovery/$BACKUP_TYPE/$DATE/"
echo "  • 本地完整：$LOCAL_FULL_BACKUP_DIR/"
echo "  • 配置备份：$LOCAL_BACKUP_DIR/"
echo ""
