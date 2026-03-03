#!/bin/bash
# test-restore.sh - 备份恢复测试脚本
# 用于验证备份包可正常解压和恢复

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_DIR="$SCRIPT_DIR/monitor/backups"
FULL_BACKUP_DIR="$SCRIPT_DIR/local_daily"
TEST_DIR="/tmp/openclaw_restore_test_$$"

echo "=== OpenClaw 备份恢复测试 ==="
echo ""

# 查找最新备份
LATEST_BACKUP=$(ls -t "$FULL_BACKUP_DIR"/openclaw_backup_*.tar.gz 2>/dev/null | head -1)

if [ -z "$LATEST_BACKUP" ]; then
    echo "❌ 错误：未找到备份文件"
    echo "   路径：$FULL_BACKUP_DIR"
    exit 1
fi

echo "📦 测试备份：$LATEST_BACKUP"
echo ""

# 创建测试目录
mkdir -p "$TEST_DIR"
cd "$TEST_DIR"

# 解压备份
echo "📥 解压备份..."
if tar -xzf "$LATEST_BACKUP" 2>&1; then
    echo "  ✅ 解压成功"
else
    echo "  ❌ 解压失败"
    rm -rf "$TEST_DIR"
    exit 1
fi

# 验证关键文件
echo ""
echo "🔍 验证关键文件..."

CRITICAL_FILES=(
    "openclaw.json"
    "SOUL.md"
    "USER.md"
    "AGENTS.md"
    "IDENTITY.md"
    "MEMORY.md"
)

all_ok=true
for f in "${CRITICAL_FILES[@]}"; do
    if [ -f "$TEST_DIR/$f" ]; then
        size=$(du -h "$TEST_DIR/$f" | cut -f1)
        echo "  ✅ $f ($size)"
    else
        echo "  ❌ $f (缺失)"
        all_ok=false
    fi
done

# 检查人格特征文件
echo ""
echo "🧠 检查人格特征文件..."
PERSONALITY_COUNT=$(find "$TEST_DIR" -maxdepth 1 -name "*.md" -type f 2>/dev/null | wc -l)
echo "  📊 人格文件：$PERSONALITY_COUNT 个"

# 检查记忆文件
echo ""
echo "📚 检查记忆文件..."
if [ -d "$TEST_DIR/memory" ]; then
    MEMORY_COUNT=$(find "$TEST_DIR/memory" -name "*.md" -type f 2>/dev/null | wc -l)
    echo "  ✅ memory/ ($MEMORY_COUNT 文件)"
else
    echo "  ❌ memory/ (缺失)"
    all_ok=false
fi

# 检查技能
echo ""
echo "🛠️  检查技能..."
if [ -d "$TEST_DIR/skills" ]; then
    SKILL_COUNT=$(find "$TEST_DIR/skills" -name "*.md" -type f 2>/dev/null | wc -l)
    echo "  ✅ skills/ ($SKILL_COUNT 文件)"
else
    echo "  ⚠️  skills/ (缺失)"
fi

# 检查凭证
echo ""
echo "🔐 检查凭证..."
if [ -d "$TEST_DIR/credentials" ]; then
    CRED_COUNT=$(find "$TEST_DIR/credentials" -type f 2>/dev/null | wc -l)
    echo "  ✅ credentials/ ($CRED_COUNT 文件)"
else
    echo "  ⚠️  credentials/ (缺失)"
fi

# 清理测试目录
echo ""
echo "🧹 清理测试目录..."
rm -rf "$TEST_DIR"
echo "  ✅ 清理完成"

# 总结
echo ""
echo "=== 测试结果 ==="
if [ "$all_ok" = true ]; then
    echo "✅ 所有关键文件完整，备份可用"
    exit 0
else
    echo "⚠️  部分文件缺失，请检查备份配置"
    exit 1
fi
