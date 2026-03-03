#!/bin/bash
# 05-verify-report.sh - 验证和报告函数库

source "$(dirname "$0")/00-environment.sh"

# ============== 验证函数 ==============

# 检查版本更新
check_version_update() {
    log_info "检查 OpenClaw 版本..."
    
    if ! command -v openclaw &> /dev/null; then
        log_warning "openclaw 命令不可用"
        return 1
    fi
    
    CURRENT_VERSION=$(openclaw --version 2>/dev/null | head -1)
    log_success "当前版本：$CURRENT_VERSION"
    
    # 检查最新版本
    log_info "检查最新版本..."
    LATEST_VERSION=$(npm view openclaw version 2>/dev/null)
    
    if [ -n "$LATEST_VERSION" ]; then
        log_info "最新版本：$LATEST_VERSION"
        
        if [ "$CURRENT_VERSION" != "$LATEST_VERSION" ]; then
            log_warning "有新版本可用"
            return 1  # 有更新
        else
            log_success "已是最新版本"
            return 0
        fi
    else
        log_warning "无法获取最新版本信息"
        return 0
    fi
}

# 用户选择是否更新
select_update_option() {
    echo ""
    echo "版本更新检查:"
    echo "[1] 立即更新到最新版本"
    echo "[2] 跳过更新"
    echo "[3] 稍后提醒"
    echo ""
    read -p "选择 [1-3]: " choice
    
    case $choice in
        1)
            log_info "更新 OpenClaw..."
            npm install -g openclaw >/dev/null 2>&1
            if command -v openclaw &> /dev/null; then
                log_success "OpenClaw 已更新到：$(openclaw --version)"
            fi
            ;;
        2|3)
            log_info "跳过更新"
            ;;
        *)
            log_warning "无效选择，跳过更新"
            ;;
    esac
    
    return 0
}

# 检查服务状态
check_services() {
    log_info "检查服务状态..."
    
    SERVICES=("openclaw-gateway" "openclaw" "xiaomi-notify")
    
    echo ""
    echo "服务状态:"
    echo "─────────────────────────────────"
    printf "%-25s %-15s %-10s\n" "服务" "状态" "开机自启"
    echo "─────────────────────────────────"
    
    for service in "${SERVICES[@]}"; do
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            STATUS="active"
        else
            STATUS="inactive"
        fi
        
        if systemctl is-enabled --quiet "$service" 2>/dev/null; then
            ENABLED="✓"
        else
            ENABLED="✗"
        fi
        
        printf "%-25s %-15s %-10s\n" "$service" "$STATUS" "$ENABLED"
    done
    echo "─────────────────────────────────"
    
    return 0
}

# 用户确认服务配置
confirm_services() {
    echo ""
    echo "服务配置:"
    echo "[1] 保持当前配置 (推荐)"
    echo "[2] 禁用某些服务"
    echo "[3] 手动配置"
    echo ""
    read -p "选择 [1-3]: " choice
    
    case $choice in
        1)
            log_info "保持当前服务配置"
            ;;
        2)
            echo "选择要禁用的服务 (空格分隔):"
            echo "  openclaw-gateway, openclaw, xiaomi-notify"
            read -p "> " services_to_disable
            for svc in $services_to_disable; do
                systemctl disable "$svc" 2>/dev/null || true
                log_info "已禁用：$svc"
            done
            ;;
        3)
            log_info "手动配置模式，请自行使用 systemctl 配置"
            ;;
        *)
            log_info "保持当前配置"
            ;;
    esac
    
    return 0
}

# 询问是否启动 Gateway
select_gateway_start() {
    echo ""
    echo "Gateway 启动:"
    echo "[1] 立即启动 Gateway"
    echo "[2] 稍后手动启动"
    echo "[3] 查看状态后决定"
    echo ""
    read -p "选择 [1-3]: " choice
    
    case $choice in
        1)
            log_info "启动 Gateway..."
            systemctl start openclaw-gateway 2>/dev/null || systemctl start openclaw 2>/dev/null
            
            sleep 3
            
            if systemctl is-active --quiet openclaw-gateway 2>/dev/null || \
               systemctl is-active --quiet openclaw 2>/dev/null; then
                log_success "Gateway 已启动"
            else
                log_warning "Gateway 启动失败"
            fi
            ;;
        2)
            log_info "Gateway 未启动"
            ;;
        3)
            openclaw status 2>/dev/null
            read -p "是否启动？[y/N]: " start_confirm
            if [[ "$start_confirm" =~ ^[Yy]$ ]]; then
                systemctl start openclaw-gateway 2>/dev/null || systemctl start openclaw 2>/dev/null
                log_success "Gateway 已启动"
            else
                log_info "Gateway 保持停止状态"
            fi
            ;;
        *)
            log_info "Gateway 保持停止状态"
            ;;
    esac
    
    return 0
}

# 询问是否运行配置向导
select_config_wizard() {
    echo ""
    echo "配置向导:"
    echo "[1] 运行配置向导 (推荐首次使用)"
    echo "[2] 跳过向导 (使用备份配置)"
    echo ""
    read -p "选择 [1-2]: " choice
    
    case $choice in
        1)
            log_info "启动配置向导..."
            openclaw config 2>/dev/null || log_warning "配置向导不可用"
            ;;
        2)
            log_info "跳过配置向导"
            ;;
        *)
            log_info "跳过配置向导"
            ;;
    esac
    
    return 0
}

# ============== 报告生成 ==============

# 生成恢复报告
generate_report() {
    local backup_file="$1"
    
    REPORT_FILE="/tmp/openclaw_restore_report_$(date +%Y%m%d-%H%M%S).txt"
    
    cat > "$REPORT_FILE" << EOF
================================================================================
                        OpenClaw 恢复报告
================================================================================

恢复时间：$(date '+%Y-%m-%d %H:%M:%S')
备份文件：$(basename "$backup_file")
备份日期：$(stat -c %y "$backup_file" 2>/dev/null | cut -d' ' -f1)

--------------------------------------------------------------------------------
                            恢复内容
--------------------------------------------------------------------------------
✅ 人格特征文件：$(find "$WORKSPACE_DIR" -maxdepth 1 -name "*.md" 2>/dev/null | wc -l) 个
✅ 记忆文件：$(find "$WORKSPACE_DIR/memory" -name "*.md" 2>/dev/null | wc -l) 个
✅ 向量数据库：$([ -d "$WORKSPACE_DIR/memory-db" ] && echo "完整" || echo "缺失")
✅ 自定义技能：$(find "$AGENTS_DIR/skills" -name "SKILL.md" 2>/dev/null | wc -l) 个
✅ 凭证文件：$(find "$OPENCLAW_DIR/credentials" -type f 2>/dev/null | wc -l) 个

--------------------------------------------------------------------------------
                            服务状态
--------------------------------------------------------------------------------
EOF

    for service in openclaw-gateway openclaw xiaomi-notify; do
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            echo "✅ $service: 运行中" >> "$REPORT_FILE"
        else
            echo "⏸️  $service: 已停止" >> "$REPORT_FILE"
        fi
    done

    cat >> "$REPORT_FILE" << EOF

--------------------------------------------------------------------------------
                            版本信息
--------------------------------------------------------------------------------
OpenClaw 版本：$(openclaw --version 2>/dev/null || echo "未知")
Node.js 版本：$(node -v 2>/dev/null || echo "未安装")
npm 版本：$(npm -v 2>/dev/null || echo "未安装")

--------------------------------------------------------------------------------
                          后续操作指南
--------------------------------------------------------------------------------
1. 检查状态：openclaw status
2. 配置向导：openclaw config
3. 查看日志：openclaw logs --follow
4. 备份日志：cat $HOME/.openclaw/workspace/backup/disaster_recovery/backup_log.txt

--------------------------------------------------------------------------------
                            日志文件
--------------------------------------------------------------------------------
恢复日志：$LOG_FILE
详细日志：/tmp/openclaw-restore-*.log

================================================================================
                        恢复完成！
================================================================================
EOF

    log_success "恢复报告已生成：$REPORT_FILE"
    
    # 显示报告
    echo ""
    cat "$REPORT_FILE"
    
    return 0
}

# 发送完成通知
send_notification() {
    log_info "发送完成通知..."
    
    # 尝试使用 notify.sh
    NOTIFY_SCRIPT="$WORKSPACE_DIR/backup/notify.sh"
    
    if [ -x "$NOTIFY_SCRIPT" ]; then
        bash "$NOTIFY_SCRIPT" send "✅ OpenClaw 恢复完成" 2>/dev/null && \
            log_success "通知已发送" || \
            log_warning "通知发送失败"
    else
        log_info "通知脚本不存在，跳过通知"
    fi
    
    return 0
}

# ============== 主函数 ==============

# 验证和配置主流程
verify_and_configure() {
    log_info "=== 验证与配置 ==="
    
    # 检查版本
    if ! check_version_update; then
        select_update_option
    fi
    
    # 检查服务
    check_services
    confirm_services
    
    # Gateway 启动
    select_gateway_start
    
    # 配置向导
    select_config_wizard
    
    log_success "验证与配置完成"
    return 0
}

# 完成报告主流程
generate_final_report() {
    local backup_file="$1"
    
    log_info "=== 完成报告 ==="
    
    generate_report "$backup_file"
    send_notification
    
    log_success "完成报告已生成"
    return 0
}
