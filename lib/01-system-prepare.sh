#!/bin/bash
# 01-system-prepare.sh - 系统准备函数库

source "$(dirname "$0")/00-environment.sh"

# ============== SSH 配置 ==============

# 检查 SSH 状态
check_ssh_status() {
    log_info "检查 SSH 服务..."
    
    if systemctl is-active --quiet ssh; then
        log_success "SSH 服务已运行"
        return 0
    else
        log_warning "SSH 服务未运行"
        return 1
    fi
}

# 安装 SSH 服务器
install_ssh() {
    log_info "安装 SSH 服务器..."
    
    if ! apt-get update >/dev/null 2>&1; then
        log_error "apt update 失败"
        return 1
    fi
    
    if apt-get install -y openssh-server >/dev/null 2>&1; then
        log_success "SSH 服务器安装完成"
        return 0
    else
        log_error "SSH 服务器安装失败"
        return 1
    fi
}

# 配置 SSH
configure_ssh() {
    log_info "配置 SSH..."
    
    # 备份原配置
    cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup.$(date +%Y%m%d-%H%M%S)
    
    # 启用密码登录（临时，方便首次连接）
    sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
    sed -i 's/^#*PermitRootLogin.*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config
    
    # 重启 SSH
    systemctl restart ssh
    
    log_success "SSH 配置完成"
    return 0
}

# 配置防火墙
configure_firewall() {
    log_info "配置防火墙..."
    
    # 检查 ufw 状态
    if command -v ufw &> /dev/null; then
        if ! ufw status | grep -q "22/tcp.*ALLOW"; then
            log_info "开放 SSH 端口 (22)..."
            ufw allow 22/tcp >/dev/null 2>&1
            log_success "SSH 端口已开放"
        else
            log_success "SSH 端口已开放"
        fi
        
        if ! ufw status | grep -q "Status: active"; then
            log_info "启用防火墙..."
            echo "y" | ufw enable >/dev/null 2>&1
            log_success "防火墙已启用"
        fi
    else
        log_warning "ufw 未安装，跳过防火墙配置"
    fi
    
    return 0
}

# ============== 禁止休眠 ==============

# 禁止系统休眠
disable_sleep() {
    log_info "禁止系统休眠..."
    
    # Mask 休眠目标
    systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target 2>/dev/null
    
    # 禁用屏幕休眠
    if [ -f /etc/systemd/logind.conf ]; then
        sed -i 's/^#*HandleLidSwitch=.*/HandleLidSwitch=ignore/' /etc/systemd/logind.conf
        sed -i 's/^#*HandleLidSwitchExternalPower=.*/HandleLidSwitchExternalPower=ignore/' /etc/systemd/logind.conf
        sed -i 's/^#*IdleAction=.*/IdleAction=ignore/' /etc/systemd/logind.conf
        systemctl restart systemd-logind 2>/dev/null || true
    fi
    
    log_success "系统休眠已禁止"
    return 0
}

# 保持网络连接
keep_network_alive() {
    log_info "配置网络连接保持..."
    
    # 禁用 WiFi 节能模式
    if [ -d /etc/NetworkManager/conf.d ]; then
        cat > /etc/NetworkManager/conf.d/wifi-powersave.conf << 'EOF'
[connection]
wifi.powersave = 2
EOF
        systemctl restart NetworkManager 2>/dev/null || true
        log_success "WiFi 节能模式已禁用"
    fi
    
    return 0
}

# ============== 系统更新 ==============

# 更新系统
update_system() {
    log_info "更新系统..."
    
    echo "是否更新系统到最新？"
    echo "[1] 立即更新 (推荐，可能需要较长时间)"
    echo "[2] 跳过更新"
    echo "[3] 仅更新软件源"
    echo ""
    read -p "选择 [1-3]: " choice
    
    case $choice in
        1)
            log_info "执行完整系统更新..."
            apt-get update -qq
            apt-get upgrade -y -qq
            apt-get dist-upgrade -y -qq
            apt-get autoremove -y -qq
            log_success "系统更新完成"
            ;;
        2)
            log_info "跳过系统更新"
            ;;
        3)
            log_info "更新软件源..."
            apt-get update -qq
            log_success "软件源更新完成"
            ;;
        *)
            log_warning "无效选择，跳过更新"
            ;;
    esac
    
    return 0
}

# ============== 安装依赖 ==============

# 安装 Node.js
install_nodejs() {
    log_info "检查 Node.js..."
    
    if command -v node &> /dev/null; then
        NODE_VERSION=$(node -v)
        log_success "Node.js 已安装：$NODE_VERSION"
        
        # 检查版本
        NODE_MAJOR=$(node -v | cut -d. -f1 | tr -d 'v')
        if [ "$NODE_MAJOR" -lt 18 ]; then
            log_warning "Node.js 版本过旧，建议 v18+"
        fi
        
        return 0
    fi
    
    log_info "安装 Node.js..."
    
    # 使用 NodeSource
    curl -fsSL https://deb.nodesource.com/setup_20.x | bash - >/dev/null 2>&1
    apt-get install -y nodejs >/dev/null 2>&1
    
    if command -v node &> /dev/null; then
        log_success "Node.js 安装完成：$(node -v)"
        return 0
    else
        log_error "Node.js 安装失败"
        return 1
    fi
}

# 安装 npm/pnpm
install_npm() {
    log_info "检查 npm..."
    
    if command -v npm &> /dev/null; then
        log_success "npm 已安装：$(npm -v)"
        return 0
    fi
    
    # npm 通常随 Node.js 一起安装
    if command -v node &> /dev/null; then
        log_warning "Node.js 已安装但 npm 缺失，尝试修复..."
        apt-get install -y npm >/dev/null 2>&1
    fi
    
    return 0
}

# 安装其他依赖
install_dependencies() {
    log_info "安装其他依赖..."
    
    DEPS=(
        lftp        # FTP 客户端
        rsync       # 文件同步
        curl        # HTTP 客户端
        git         # 版本控制
        jq          # JSON 处理
        md5sum      # MD5 校验
        tar         # 压缩工具
    )
    
    MISSING=()
    
    for dep in "${DEPS[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            MISSING+=("$dep")
        fi
    done
    
    if [ ${#MISSING[@]} -gt 0 ]; then
        log_info "安装缺失的依赖：${MISSING[*]}"
        apt-get install -y "${MISSING[@]}" >/dev/null 2>&1
        
        # 验证
        for dep in "${MISSING[@]}"; do
            if command -v "$dep" &> /dev/null; then
                log_success "$dep 安装完成"
            else
                log_warning "$dep 安装失败"
            fi
        done
    else
        log_success "所有依赖已安装"
    fi
    
    return 0
}

# ============== 主函数 ==============

# 系统准备主流程
prepare_system() {
    log_info "=== 系统准备 ==="
    
    # SSH
    if ! check_ssh_status; then
        install_ssh || return 1
        configure_ssh || return 1
    fi
    configure_firewall || true
    
    # 禁止休眠
    disable_sleep || true
    keep_network_alive || true
    
    # 系统更新
    update_system || true
    
    # 安装依赖
    install_nodejs || return 1
    install_npm || return 1
    install_dependencies || return 1
    
    log_success "系统准备完成"
    return 0
}
