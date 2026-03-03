#!/bin/bash
# 02-install-openclaw.sh - OpenClaw 安装函数库

source "$(dirname "$0")/00-environment.sh"

# ============== 检查安装 ==============

# 检查 OpenClaw 是否已安装
check_openclaw_installed() {
    log_info "检查 OpenClaw 安装状态..."
    
    # 检查命令
    if command -v openclaw &> /dev/null; then
        OC_VERSION=$(openclaw --version 2>/dev/null | head -1)
        log_success "OpenClaw 已安装：$OC_VERSION"
        return 0
    fi
    
    # 检查目录
    if [ -d "$HOME/.openclaw" ]; then
        log_warning "OpenClaw 目录存在，但命令不可用"
        return 1
    fi
    
    log_info "OpenClaw 未安装"
    return 1
}

# 检查 Gateway 状态
check_gateway_status() {
    if systemctl is-active --quiet openclaw-gateway 2>/dev/null || \
       systemctl is-active --quiet openclaw 2>/dev/null; then
        return 0
    fi
    return 1
}

# 停止 Gateway
stop_gateway() {
    log_info "停止 Gateway 服务..."
    
    # 尝试多种服务名
    for service in openclaw-gateway openclaw; do
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            systemctl stop "$service" 2>/dev/null
            log_success "已停止 $service"
            break
        fi
    done
    
    # 确保进程已停止
    pkill -f "openclaw-gateway" 2>/dev/null || true
    sleep 2
    
    if ! check_gateway_status; then
        log_success "Gateway 已停止"
        return 0
    else
        log_warning "Gateway 未能完全停止"
        return 1
    fi
}

# ============== 安装方式 ==============

# 方式 1: npm 安装
install_with_npm() {
    log_info "使用 npm 安装 OpenClaw..."
    
    # 全局安装
    npm install -g openclaw 2>&1 | tee /tmp/openclaw-install.log
    
    if command -v openclaw &> /dev/null; then
        log_success "OpenClaw 安装完成 (npm)"
        return 0
    else
        log_error "OpenClaw 安装失败"
        return 1
    fi
}

# 方式 2: pnpm 安装
install_with_pnpm() {
    log_info "使用 pnpm 安装 OpenClaw..."
    
    # 检查 pnpm
    if ! command -v pnpm &> /dev/null; then
        log_info "安装 pnpm..."
        npm install -g pnpm >/dev/null 2>&1
    fi
    
    # 全局安装
    pnpm add -g openclaw 2>&1 | tee /tmp/openclaw-install.log
    
    if command -v openclaw &> /dev/null; then
        log_success "OpenClaw 安装完成 (pnpm)"
        return 0
    else
        log_error "OpenClaw 安装失败"
        return 1
    fi
}

# 方式 3: 官方脚本安装
install_with_script() {
    log_info "使用官方脚本安装 OpenClaw..."
    
    # 下载官方安装脚本
    INSTALL_SCRIPT="/tmp/openclaw-install.sh"
    
    # 尝试多个源
    SOURCES=(
        "https://raw.githubusercontent.com/openclaw/openclaw/main/install.sh"
        "https://raw.githubusercontent.com/openclaw/openclaw/master/scripts/install.sh"
    )
    
    for url in "${SOURCES[@]}"; do
        log_info "尝试下载：$url"
        if curl -fsSL "$url" -o "$INSTALL_SCRIPT" 2>/dev/null; then
            log_success "下载成功"
            break
        fi
    done
    
    if [ ! -f "$INSTALL_SCRIPT" ] || [ ! -s "$INSTALL_SCRIPT" ]; then
        log_error "无法下载官方安装脚本"
        log_info "回退到 npm 安装"
        install_with_npm
        return $?
    fi
    
    # 执行安装脚本
    chmod +x "$INSTALL_SCRIPT"
    bash "$INSTALL_SCRIPT" 2>&1 | tee /tmp/openclaw-install.log
    
    if command -v openclaw &> /dev/null; then
        log_success "OpenClaw 安装完成 (官方脚本)"
        return 0
    else
        log_error "OpenClaw 安装失败"
        return 1
    fi
}

# 方式 4: 手动安装
install_manual() {
    log_info "手动安装模式..."
    
    echo ""
    echo "手动安装步骤:"
    echo "1. 确保 Node.js v18+ 已安装"
    echo "2. 运行：npm install -g openclaw"
    echo "3. 运行：openclaw init"
    echo ""
    echo "完成后按回车继续..."
    read
    
    if command -v openclaw &> /dev/null; then
        log_success "OpenClaw 已可用"
        return 0
    else
        log_error "OpenClaw 仍未安装"
        return 1
    fi
}

# 选择安装方式
select_install_method() {
    log_info "选择 OpenClaw 安装方式"
    
    echo ""
    echo "请选择安装方式:"
    echo "[1] npm 安装 (推荐，简单快速)"
    echo "[2] pnpm 安装 (如果你用 pnpm)"
    echo "[3] 官方脚本安装 (完整部署)"
    echo "[4] 手动安装 (高级用户)"
    echo ""
    read -p "选择 [1-4]: " choice
    
    case $choice in
        1) install_with_npm ;;
        2) install_with_pnpm ;;
        3) install_with_script ;;
        4) install_manual ;;
        *)
            log_error "无效选择"
            return 1
            ;;
    esac
    
    return $?
}

# ============== 验证安装 ==============

# 验证 OpenClaw 安装
verify_installation() {
    log_info "验证 OpenClaw 安装..."
    
    # 检查命令
    if ! command -v openclaw &> /dev/null; then
        log_error "openclaw 命令不可用"
        return 1
    fi
    
    # 检查版本
    OC_VERSION=$(openclaw --version 2>/dev/null | head -1)
    log_success "OpenClaw 版本：$OC_VERSION"
    
    # 检查目录
    if [ ! -d "$HOME/.openclaw" ]; then
        log_warning "OpenClaw 目录不存在，可能需要初始化"
    else
        log_success "OpenClaw 目录存在"
    fi
    
    # 尝试获取状态
    if openclaw status >/dev/null 2>&1; then
        log_success "OpenClaw 状态检查通过"
    else
        log_warning "OpenClaw 状态检查失败 (可能是未配置)"
    fi
    
    return 0
}

# ============== 主函数 ==============

# OpenClaw 部署主流程
deploy_openclaw() {
    log_info "=== 部署 OpenClaw ==="
    
    # 检查是否已安装
    if check_openclaw_installed; then
        log_success "OpenClaw 已安装"
        
        # 检查 Gateway 是否运行
        if check_gateway_status; then
            log_info "Gateway 正在运行"
            read -p "是否停止 Gateway 以恢复配置？[Y/n]: " confirm
            if [[ "$confirm" =~ ^[Yy]$ ]] || [ -z "$confirm" ]; then
                stop_gateway || true
            fi
        fi
        
        return 0
    fi
    
    # 未安装，执行安装
    log_info "OpenClaw 未安装，开始安装..."
    
    # 选择安装方式
    if ! select_install_method; then
        log_error "安装方式选择失败"
        return 1
    fi
    
    # 验证安装
    if ! verify_installation; then
        log_error "安装验证失败"
        echo ""
        echo "故障排除:"
        echo "1. 检查 Node.js 版本：node -v"
        echo "2. 检查 npm: npm -v"
        echo "3. 查看安装日志：cat /tmp/openclaw-install.log"
        echo ""
        read -p "是否重试安装？[y/N]: " retry
        if [[ "$retry" =~ ^[Yy]$ ]]; then
            deploy_openclaw
        else
            return 1
        fi
    fi
    
    log_success "OpenClaw 部署完成"
    return 0
}
