#!/bin/bash
# 00-environment.sh - 环境检查函数库

# ============== 工具函数 ==============

# 颜色输出
log_info() { echo -e "\033[0;34m[INFO]\033[0m $1"; }
log_success() { echo -e "\033[0;32m[OK]\033[0m $1"; }
log_warning() { echo -e "\033[0;33m[WARN]\033[0m $1"; }
log_error() { echo -e "\033[0;31m[ERROR]\033[0m $1"; }

# 日志记录
LOG_FILE="/tmp/openclaw-restore-$(date +%Y%m%d-%H%M%S).log"
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# 检查是否 root 或 sudo
check_root() {
    if [ "$EUID" -ne 0 ]; then
        log_warning "需要 sudo 权限，尝试获取..."
        if ! sudo -v 2>/dev/null; then
            log_error "无法获取 sudo 权限"
            return 1
        fi
    fi
    return 0
}

# ============== 系统检查 ==============

# 检查操作系统
check_os() {
    log_info "检查操作系统..."
    
    if [ -f /etc/os-release ]; then
        source /etc/os-release
        OS_NAME="$ID"
        OS_VERSION="$VERSION_ID"
        
        if [ "$OS_NAME" != "ubuntu" ]; then
            log_warning "检测到非 Ubuntu 系统：$OS_NAME $OS_VERSION"
            log_warning "本脚本针对 Ubuntu 优化，其他系统可能不兼容"
            
            read -p "是否继续？[y/N]: " confirm
            if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
                log_error "用户取消"
                return 1
            fi
        else
            log_success "操作系统：Ubuntu $OS_VERSION"
        fi
    else
        log_error "无法识别操作系统"
        return 1
    fi
    
    return 0
}

# 检查硬件架构
check_arch() {
    log_info "检查硬件架构..."
    
    ARCH=$(uname -m)
    case $ARCH in
        x86_64)
            log_success "架构：x86_64 (AMD64)"
            ;;
        aarch64|arm64)
            log_success "架构：ARM64"
            ;;
        *)
            log_warning "未知架构：$ARCH，可能不兼容"
            ;;
    esac
    
    return 0
}

# 检查内存
check_memory() {
    log_info "检查内存..."
    
    TOTAL_MEM=$(free -m | awk '/^Mem:/{print $2}')
    
    if [ "$TOTAL_MEM" -lt 2048 ]; then
        log_warning "内存不足：${TOTAL_MEM}MB (推荐至少 2GB)"
        log_warning "OpenClaw 可能运行缓慢"
    else
        log_success "内存：${TOTAL_MEM}MB"
    fi
    
    return 0
}

# 检查磁盘空间
check_disk() {
    log_info "检查磁盘空间..."
    
    AVAILABLE=$(df -m /home | awk 'NR==2{print $4}')
    
    if [ "$AVAILABLE" -lt 10240 ]; then
        log_warning "可用磁盘不足：${AVAILABLE}MB (推荐至少 10GB)"
    else
        log_success "可用磁盘：${AVAILABLE}MB"
    fi
    
    return 0
}

# 检查网络连接
check_network() {
    log_info "检查网络连接..."
    
    if ping -c 2 -W 2 8.8.8.8 >/dev/null 2>&1; then
        log_success "网络连接正常"
        return 0
    else
        log_error "无法连接到互联网"
        log_error "请检查网络设置后重试"
        return 1
    fi
}

# 检查当前用户
check_user() {
    CURRENT_USER=$(whoami)
    CURRENT_HOME="$HOME"
    
    log_success "当前用户：$CURRENT_USER"
    log_success "用户目录：$CURRENT_HOME"
    
    # 设置目标路径
    OPENCLAW_DIR="$CURRENT_HOME/.openclaw"
    WORKSPACE_DIR="$OPENCLAW_DIR/workspace"
    AGENTS_DIR="$CURRENT_HOME/.agents"
    
    return 0
}

# 综合环境检查
check_environment() {
    log_info "=== 环境检查 ==="
    
    local failed=0
    
    check_os || ((failed++))
    check_arch || ((failed++))
    check_memory || ((failed++))
    check_disk || ((failed++))
    check_network || ((failed++))
    check_user || ((failed++))
    
    if [ $failed -gt 0 ]; then
        log_warning "环境检查有 $failed 项警告/错误"
        read -p "是否继续？[y/N]: " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            return 1
        fi
    else
        log_success "环境检查通过"
    fi
    
    return 0
}
