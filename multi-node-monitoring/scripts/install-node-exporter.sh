#!/bin/bash

# Node Exporter 安装脚本
# 用于在新节点上安装和配置 Node Exporter

set -e

# 配置变量
NODE_EXPORTER_VERSION="1.6.1"
NODE_EXPORTER_USER="node_exporter"
NODE_EXPORTER_GROUP="node_exporter"
NODE_EXPORTER_DIR="/opt/node_exporter"
NODE_EXPORTER_SERVICE="node_exporter"
PROMETHEUS_SERVER="localhost:9090"  # 修改为您的Prometheus服务器地址

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查是否为root用户
check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "此脚本需要root权限运行"
        exit 1
    fi
}

# 检测操作系统
detect_os() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$NAME
        VER=$VERSION_ID
    elif type lsb_release >/dev/null 2>&1; then
        OS=$(lsb_release -si)
        VER=$(lsb_release -sr)
    elif [[ -f /etc/lsb-release ]]; then
        . /etc/lsb-release
        OS=$DISTRIB_ID
        VER=$DISTRIB_RELEASE
    elif [[ -f /etc/debian_version ]]; then
        OS=Debian
        VER=$(cat /etc/debian_version)
    elif [[ -f /etc/SuSe-release ]]; then
        OS=SuSE
    elif [[ -f /etc/redhat-release ]]; then
        OS=RedHat
    else
        OS=$(uname -s)
        VER=$(uname -r)
    fi
    
    log_info "检测到操作系统: $OS $VER"
}

# 安装依赖
install_dependencies() {
    log_info "安装依赖包..."
    
    case $OS in
        *Ubuntu*|*Debian*)
            apt-get update
            apt-get install -y wget curl systemd
            ;;
        *CentOS*|*RedHat*|*Rocky*|*AlmaLinux*)
            yum install -y wget curl systemd
            ;;
        *Amazon*)
            yum install -y wget curl systemd
            ;;
        *)
            log_warn "未知操作系统，请手动安装依赖: wget, curl, systemd"
            ;;
    esac
}

# 创建用户和组
create_user() {
    log_info "创建用户和组..."
    
    if ! getent group $NODE_EXPORTER_GROUP >/dev/null 2>&1; then
        groupadd $NODE_EXPORTER_GROUP
    fi
    
    if ! getent passwd $NODE_EXPORTER_USER >/dev/null 2>&1; then
        useradd -r -s /bin/false -g $NODE_EXPORTER_GROUP $NODE_EXPORTER_USER
    fi
}

# 下载和安装 Node Exporter
install_node_exporter() {
    log_info "下载 Node Exporter v$NODE_EXPORTER_VERSION..."
    
    # 创建安装目录
    mkdir -p $NODE_EXPORTER_DIR
    
    # 下载
    cd /tmp
    wget -q "https://github.com/prometheus/node_exporter/releases/download/v${NODE_EXPORTER_VERSION}/node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz"
    
    if [[ ! -f "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz" ]]; then
        log_error "下载失败"
        exit 1
    fi
    
    # 解压
    tar -xzf "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz"
    
    # 安装
    cp "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64/node_exporter" $NODE_EXPORTER_DIR/
    chown $NODE_EXPORTER_USER:$NODE_EXPORTER_GROUP $NODE_EXPORTER_DIR/node_exporter
    chmod +x $NODE_EXPORTER_DIR/node_exporter
    
    # 清理
    rm -rf "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64"*
    
    log_info "Node Exporter 安装完成"
}

# 创建配置文件
create_config() {
    log_info "创建配置文件..."
    
    cat > $NODE_EXPORTER_DIR/node_exporter.yml << EOF
# Node Exporter 配置文件
global:
  scrape_interval: 15s

# 收集器配置
collectors:
  # 启用进程收集器
  process:
    enabled: true
  
  # 启用文本文件收集器
  textfile:
    enabled: true
    directory: /var/lib/node_exporter/textfile_collector
  
  # 启用系统收集器
  cpu:
    enabled: true
  memory:
    enabled: true
  diskstats:
    enabled: true
  filesystem:
    enabled: true
  netdev:
    enabled: true
  uname:
    enabled: true
  vmstat:
    enabled: true
  time:
    enabled: true
  loadavg:
    enabled: true
  stat:
    enabled: true
  filefd:
    enabled: true
  netstat:
    enabled: true
  sockstat:
    enabled: true
  textfile:
    enabled: true
    directory: /var/lib/node_exporter/textfile_collector

# 日志配置
log:
  level: info
  format: json
EOF

    # 创建文本文件收集器目录
    mkdir -p /var/lib/node_exporter/textfile_collector
    chown -R $NODE_EXPORTER_USER:$NODE_EXPORTER_GROUP /var/lib/node_exporter
    
    log_info "配置文件创建完成"
}

# 创建 systemd 服务
create_service() {
    log_info "创建 systemd 服务..."
    
    cat > /etc/systemd/system/$NODE_EXPORTER_SERVICE.service << EOF
[Unit]
Description=Node Exporter
Documentation=https://github.com/prometheus/node_exporter
After=network.target

[Service]
Type=simple
User=$NODE_EXPORTER_USER
Group=$NODE_EXPORTER_GROUP
ExecStart=$NODE_EXPORTER_DIR/node_exporter \\
    --config.file=$NODE_EXPORTER_DIR/node_exporter.yml \\
    --web.listen-address=:9100 \\
    --web.telemetry-path=/metrics \\
    --collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc)($$|/) \\
    --collector.processes \\
    --collector.textfile.directory=/var/lib/node_exporter/textfile_collector

Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

    # 重新加载 systemd
    systemctl daemon-reload
    
    log_info "systemd 服务创建完成"
}

# 配置防火墙
configure_firewall() {
    log_info "配置防火墙..."
    
    case $OS in
        *Ubuntu*|*Debian*)
            if command -v ufw >/dev/null 2>&1; then
                ufw allow 9100/tcp
                log_info "UFW 防火墙规则已添加"
            fi
            ;;
        *CentOS*|*RedHat*|*Rocky*|*AlmaLinux*)
            if command -v firewall-cmd >/dev/null 2>&1; then
                firewall-cmd --permanent --add-port=9100/tcp
                firewall-cmd --reload
                log_info "firewalld 防火墙规则已添加"
            fi
            ;;
        *)
            log_warn "请手动配置防火墙，开放端口 9100"
            ;;
    esac
}

# 启动服务
start_service() {
    log_info "启动 Node Exporter 服务..."
    
    systemctl enable $NODE_EXPORTER_SERVICE
    systemctl start $NODE_EXPORTER_SERVICE
    
    # 检查服务状态
    sleep 3
    if systemctl is-active --quiet $NODE_EXPORTER_SERVICE; then
        log_info "Node Exporter 服务启动成功"
    else
        log_error "Node Exporter 服务启动失败"
        systemctl status $NODE_EXPORTER_SERVICE
        exit 1
    fi
}

# 验证安装
verify_installation() {
    log_info "验证安装..."
    
    # 检查服务状态
    if systemctl is-active --quiet $NODE_EXPORTER_SERVICE; then
        log_info "✓ 服务运行正常"
    else
        log_error "✗ 服务未运行"
        return 1
    fi
    
    # 检查端口
    if netstat -tuln | grep ":9100 " >/dev/null 2>&1; then
        log_info "✓ 端口 9100 监听正常"
    else
        log_error "✗ 端口 9100 未监听"
        return 1
    fi
    
    # 检查metrics端点
    if curl -s http://localhost:9100/metrics | grep -q "node_exporter_build_info"; then
        log_info "✓ Metrics 端点响应正常"
    else
        log_error "✗ Metrics 端点响应异常"
        return 1
    fi
    
    log_info "安装验证完成！"
}

# 显示配置信息
show_config_info() {
    log_info "=== 安装完成 ==="
    echo "Node Exporter 版本: $NODE_EXPORTER_VERSION"
    echo "安装目录: $NODE_EXPORTER_DIR"
    echo "配置文件: $NODE_EXPORTER_DIR/node_exporter.yml"
    echo "服务名称: $NODE_EXPORTER_SERVICE"
    echo "监听端口: 9100"
    echo "Metrics 端点: http://localhost:9100/metrics"
    echo ""
    echo "服务管理命令:"
    echo "  启动: systemctl start $NODE_EXPORTER_SERVICE"
    echo "  停止: systemctl stop $NODE_EXPORTER_SERVICE"
    echo "  重启: systemctl restart $NODE_EXPORTER_SERVICE"
    echo "  状态: systemctl status $NODE_EXPORTER_SERVICE"
    echo "  日志: journalctl -u $NODE_EXPORTER_SERVICE -f"
    echo ""
    echo "下一步: 在 Prometheus 中添加此节点作为监控目标"
}

# 主函数
main() {
    log_info "开始安装 Node Exporter..."
    
    check_root
    detect_os
    install_dependencies
    create_user
    install_node_exporter
    create_config
    create_service
    configure_firewall
    start_service
    verify_installation
    show_config_info
    
    log_info "Node Exporter 安装完成！"
}

# 运行主函数
main "$@"
