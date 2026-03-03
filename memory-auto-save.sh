#!/bin/bash
# memory-auto-save.sh - 自动保存会话记忆

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MEMORY_DIR="$HOME/.openclaw/workspace/memory"
TODAY=$(date +%Y-%m-%d)
DAILY_NOTE="$MEMORY_DIR/$TODAY.md"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

# 检查是否有活跃会话需要保存
check_and_save_sessions() {
    log "检查会话记忆..."
    
    # 获取活跃会话列表
    local sessions=$(openclaw sessions list --json 2>/dev/null)
    
    if [ -z "$sessions" ]; then
        log "无活跃会话"
        return 0
    fi
    
    # 检查每个会话的最后活动时间
    # 如果超过 30 分钟未活动，标记为需要保存
    
    # 这里调用 AI 会话来保存记忆
    # 通过 sessions_send 发送消息到活跃会话，触发保存
    
    log "会话检查完成"
}

# 创建或更新每日笔记
update_daily_note() {
    local summary="$1"
    
    if [ ! -f "$DAILY_NOTE" ]; then
        cat > "$DAILY_NOTE" << EOF
# Session: $(date '+%Y-%m-%d %H:%M:%S')

## 今日摘要

$summary

---

## 任务记录

（待记录...）

---

## 重要发现

（待记录...）
EOF
        log "创建每日笔记：$DAILY_NOTE"
    else
        # 追加内容
        echo "" >> "$DAILY_NOTE"
        echo "## $(date '+%H:%M')" >> "$DAILY_NOTE"
        echo "$summary" >> "$DAILY_NOTE"
        log "更新每日笔记：$DAILY_NOTE"
    fi
}

# 主逻辑
main() {
    log "=== 记忆自动保存 ==="
    
    check_and_save_sessions
    
    log "完成"
}

main "$@"
