#!/bin/bash

# 多节点监控管理脚本
# 用于管理 Prometheus 监控的多个节点

set -e

# 配置变量
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$SCRIPT_DIR/../configs"
TEMPLATE_DIR="$SCRIPT_DIR/../templates"
NODES_FILE="$CONFIG_DIR/nodes.conf"
PROMETHEUS_CONFIG="$SCRIPT_DIR/../../prometheus/prometheus.yml"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

log_debug() {
    echo -e "${BLUE}[DEBUG]${NC} $1"
}

# 检查依赖
check_dependencies() {
    if ! command -v docker-compose >/dev/null 2>&1; then
        log_error "docker-compose 未安装"
        exit 1
    fi
    
    if ! command -v curl >/dev/null 2>&1; then
        log_error "curl 未安装"
        exit 1
    fi
}

# 创建必要的目录
create_directories() {
    mkdir -p "$CONFIG_DIR" "$TEMPLATE_DIR"
    
    if [[ ! -f "$NODES_FILE" ]]; then
        cat > "$NODES_FILE" << EOF
# 监控节点配置文件
# 格式: NODE_NAME|NODE_IP|NODE_PORT|NODE_DESCRIPTION|NODE_TAGS
# 示例: web-server-01|192.168.1.100|9100|Web服务器1|env:prod,role:web
EOF
    fi
}

# 显示帮助信息
show_help() {
    cat << EOF
多节点监控管理脚本

用法: $0 [命令] [参数]

命令:
  add <节点名> <IP地址> [端口] [描述] [标签]    添加新节点
  remove <节点名>                               删除节点
  list                                          列出所有节点
  status                                        检查所有节点状态
  test <节点名>                                 测试节点连接
  update-prometheus                             更新Prometheus配置
  restart-prometheus                            重启Prometheus服务
  install <节点名> <SSH连接信息>                远程安装Node Exporter

示例:
  $0 add web-server-01 192.168.1.100 9100 "Web服务器1" "env:prod,role:web"
  $0 remove web-server-01
  $0 list
  $0 status
  $0 test web-server-01
  $0 update-prometheus
  $0 restart-prometheus
  $0 install web-server-01 user@192.168.1.100

EOF
}

# 添加新节点
add_node() {
    local node_name="$1"
    local node_ip="$2"
    local node_port="${3:-9100}"
    local node_desc="${4:-$node_name}"
    local node_tags="${5:-}"
    
    if [[ -z "$node_name" || -z "$node_ip" ]]; then
        log_error "节点名和IP地址不能为空"
        show_help
        exit 1
    fi
    
    # 检查节点名是否已存在
    if grep -q "^$node_name|" "$NODES_FILE"; then
        log_error "节点名 '$node_name' 已存在"
        exit 1
    fi
    
    # 验证IP地址格式
    if ! [[ $node_ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        log_error "无效的IP地址: $node_ip"
        exit 1
    fi
    
    # 验证端口号
    if ! [[ $node_port =~ ^[0-9]+$ ]] || [ $node_port -lt 1 ] || [ $node_port -gt 65535 ]; then
        log_error "无效的端口号: $node_port"
        exit 1
    fi
    
    # 添加节点到配置文件
    echo "$node_name|$node_ip|$node_port|$node_desc|$node_tags" >> "$NODES_FILE"
    
    log_info "节点 '$node_name' 添加成功"
    log_info "IP: $node_ip, 端口: $node_port, 描述: $node_desc"
    
    # 询问是否立即更新Prometheus配置
    read -p "是否立即更新Prometheus配置? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        update_prometheus_config
    fi
}

# 删除节点
remove_node() {
    local node_name="$1"
    
    if [[ -z "$node_name" ]]; then
        log_error "节点名不能为空"
        show_help
        exit 1
    fi
    
    # 检查节点是否存在
    if ! grep -q "^$node_name|" "$NODES_FILE"; then
        log_error "节点名 '$node_name' 不存在"
        exit 1
    fi
    
    # 删除节点
    sed -i "/^$node_name|/d" "$NODES_FILE"
    
    log_info "节点 '$node_name' 删除成功"
    
    # 询问是否立即更新Prometheus配置
    read -p "是否立即更新Prometheus配置? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        update_prometheus_config
    fi
}

# 列出所有节点
list_nodes() {
    if [[ ! -s "$NODES_FILE" ]]; then
        log_info "没有配置任何监控节点"
        return
    fi
    
    echo "当前配置的监控节点:"
    echo "========================"
    
    # 跳过注释行，显示节点信息
    grep -v '^#' "$NODES_FILE" | while IFS='|' read -r name ip port desc tags; do
        if [[ -n "$name" ]]; then
            printf "%-20s %-15s %-6s %-30s %s\n" "$name" "$ip" "$port" "$desc" "$tags"
        fi
    done
}

# 检查节点状态
check_node_status() {
    local node_name="$1"
    local node_ip="$2"
    local node_port="$3"
    
    # 测试连接
    if curl -s --connect-timeout 5 "http://$node_ip:$node_port/metrics" >/dev/null 2>&1; then
        echo -e "${GREEN}✓${NC}"
        return 0
    else
        echo -e "${RED}✗${NC}"
        return 1
    fi
}

# 检查所有节点状态
check_all_nodes_status() {
    if [[ ! -s "$NODES_FILE" ]]; then
        log_info "没有配置任何监控节点"
        return
    fi
    
    echo "节点状态检查:"
    echo "========================"
    printf "%-20s %-15s %-6s %-10s\n" "节点名" "IP地址" "端口" "状态"
    
    local total_nodes=0
    local healthy_nodes=0
    
    # 跳过注释行，检查每个节点
    grep -v '^#' "$NODES_FILE" | while IFS='|' read -r name ip port desc tags; do
        if [[ -n "$name" ]]; then
            total_nodes=$((total_nodes + 1))
            status=$(check_node_status "$name" "$ip" "$port")
            printf "%-20s %-15s %-6s %s\n" "$name" "$ip" "$port" "$status"
            
            if [[ $? -eq 0 ]]; then
                healthy_nodes=$((healthy_nodes + 1))
            fi
        fi
    done
    
    echo "========================"
    echo "总节点数: $total_nodes, 健康节点: $healthy_nodes"
}

# 测试特定节点连接
test_node() {
    local node_name="$1"
    
    if [[ -z "$node_name" ]]; then
        log_error "节点名不能为空"
        show_help
        exit 1
    fi
    
    # 查找节点信息
    local node_info=$(grep "^$node_name|" "$NODES_FILE")
    if [[ -z "$node_info" ]]; then
        log_error "节点名 '$node_name' 不存在"
        exit 1
    fi
    
    IFS='|' read -r name ip port desc tags <<< "$node_info"
    
    log_info "测试节点: $name ($ip:$port)"
    
    # 测试连接
    if curl -s --connect-timeout 5 "http://$ip:$port/metrics" >/dev/null 2>&1; then
        log_info "✓ 连接成功"
        
        # 获取一些基本指标
        local metrics=$(curl -s --connect-timeout 5 "http://$ip:$port/metrics")
        if echo "$metrics" | grep -q "node_exporter_build_info"; then
            log_info "✓ Node Exporter 运行正常"
        else
            log_warn "⚠ Node Exporter 可能未正确运行"
        fi
        
        # 显示系统信息
        local uname=$(echo "$metrics" | grep "node_uname_info" | head -1)
        if [[ -n "$uname" ]]; then
            log_info "系统信息: $uname"
        fi
        
    else
        log_error "✗ 连接失败"
        log_info "请检查:"
        log_info "  1. 节点是否运行"
        log_info "  2. 端口是否正确"
        log_info "  3. 防火墙设置"
        log_info "  4. 网络连通性"
    fi
}

# 更新Prometheus配置
update_prometheus_config() {
    if [[ ! -f "$PROMETHEUS_CONFIG" ]]; then
        log_error "Prometheus配置文件不存在: $PROMETHEUS_CONFIG"
        exit 1
    fi
    
    log_info "更新Prometheus配置..."
    
    # 创建备份
    cp "$PROMETHEUS_CONFIG" "${PROMETHEUS_CONFIG}.backup.$(date +%Y%m%d_%H%M%S)"
    
    # 生成新的配置
    generate_prometheus_config
    
    log_info "Prometheus配置已更新"
    log_info "建议重启Prometheus服务以应用新配置"
}

# 生成Prometheus配置
generate_prometheus_config() {
    # 读取模板
    local template_file="$TEMPLATE_DIR/prometheus.yml.template"
    
    if [[ ! -f "$template_file" ]]; then
        # 如果模板不存在，创建默认模板
        create_default_template
    fi
    
    # 生成节点配置
    local nodes_config=""
    grep -v '^#' "$NODES_FILE" | while IFS='|' read -r name ip port desc tags; do
        if [[ -n "$name" ]]; then
            nodes_config+="  # $desc\n"
            nodes_config+="  - job_name: '$name'\n"
            nodes_config+="    static_configs:\n"
            nodes_config+="      - targets: ['$ip:$port']\n"
            nodes_config+="        labels:\n"
            nodes_config+="          instance: '$name'\n"
            nodes_config+="          description: '$desc'\n"
            
            # 添加标签
            if [[ -n "$tags" ]]; then
                IFS=',' read -ra tag_array <<< "$tags"
                for tag in "${tag_array[@]}"; do
                    IFS=':' read -r key value <<< "$tag"
                    if [[ -n "$key" && -n "$value" ]]; then
                        nodes_config+="          $key: '$value'\n"
                    fi
                done
            fi
            
            nodes_config+="    scrape_interval: 15s\n"
            nodes_config+="    scrape_timeout: 10s\n\n"
        fi
    done
    
    # 替换模板中的节点配置
    local temp_config=$(mktemp)
    sed "s|# NODES_CONFIG_PLACEHOLDER|$nodes_config|g" "$template_file" > "$temp_config"
    
    # 更新Prometheus配置
    mv "$temp_config" "$PROMETHEUS_CONFIG"
}

# 创建默认Prometheus模板
create_default_template() {
    local template_file="$TEMPLATE_DIR/prometheus.yml.template"
    
    mkdir -p "$TEMPLATE_DIR"
    
    cat > "$template_file" << 'EOF'
global:
  scrape_interval: 15s
  evaluation_interval: 15s

rule_files:
  # - "first_rules.yml"
  # - "second_rules.yml"

scrape_configs:
  # Prometheus自身监控
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']
    scrape_interval: 15s

  # Node Exporter - 系统指标监控
  - job_name: 'node-exporter'
    static_configs:
      - targets: ['node-exporter:9100']
    scrape_interval: 10s
    metrics_path: /metrics
    scrape_timeout: 10s

  # cAdvisor - 容器指标监控
  - job_name: 'cadvisor'
    static_configs:
      - targets: ['cadvisor:8080']
    scrape_interval: 10s
    metrics_path: /metrics
    scrape_timeout: 10s

  # 自定义进程监控 (如果需要监控特定进程)
  - job_name: 'custom-processes'
    static_configs:
      - targets: ['localhost:9090']  # 这里可以添加自定义的进程监控端点
    scrape_interval: 30s

  # 添加更多系统监控指标
  - job_name: 'system-metrics'
    static_configs:
      - targets: ['node-exporter:9100']
    scrape_interval: 15s
    metrics_path: /metrics
    scrape_timeout: 10s
    honor_labels: true

  # 多节点监控配置
  # NODES_CONFIG_PLACEHOLDER
EOF

    log_info "已创建默认Prometheus模板: $template_file"
}

# 重启Prometheus服务
restart_prometheus() {
    log_info "重启Prometheus服务..."
    
    cd "$SCRIPT_DIR/../.."
    
    if docker-compose restart prometheus; then
        log_info "Prometheus服务重启成功"
    else
        log_error "Prometheus服务重启失败"
        exit 1
    fi
}

# 远程安装Node Exporter
install_node_exporter_remote() {
    local node_name="$1"
    local ssh_connection="$2"
    
    if [[ -z "$node_name" || -z "$ssh_connection" ]]; then
        log_error "节点名和SSH连接信息不能为空"
        show_help
        exit 1
    fi
    
    log_info "开始远程安装Node Exporter到节点: $node_name"
    log_info "SSH连接: $ssh_connection"
    
    # 检查安装脚本是否存在
    local install_script="$SCRIPT_DIR/install-node-exporter.sh"
    if [[ ! -f "$install_script" ]]; then
        log_error "安装脚本不存在: $install_script"
        exit 1
    fi
    
    # 复制安装脚本到远程节点
    log_info "复制安装脚本到远程节点..."
    if scp "$install_script" "$ssh_connection:/tmp/"; then
        log_info "脚本复制成功"
    else
        log_error "脚本复制失败"
        exit 1
    fi
    
    # 远程执行安装
    log_info "开始远程安装..."
    ssh "$ssh_connection" << 'EOF'
        chmod +x /tmp/install-node-exporter.sh
        sudo /tmp/install-node-exporter.sh
        rm /tmp/install-node-exporter.sh
EOF
    
    if [[ $? -eq 0 ]]; then
        log_info "远程安装完成！"
        log_info "请确保在Prometheus中添加此节点作为监控目标"
    else
        log_error "远程安装失败"
        exit 1
    fi
}

# 主函数
main() {
    # 检查依赖
    check_dependencies
    
    # 创建必要的目录
    create_directories
    
    # 解析命令
    case "${1:-}" in
        "add")
            add_node "$2" "$3" "$4" "$5" "$6"
            ;;
        "remove")
            remove_node "$2"
            ;;
        "list")
            list_nodes
            ;;
        "status")
            check_all_nodes_status
            ;;
        "test")
            test_node "$2"
            ;;
        "update-prometheus")
            update_prometheus_config
            ;;
        "restart-prometheus")
            restart_prometheus
            ;;
        "install")
            install_node_exporter_remote "$2" "$3"
            ;;
        "help"|"-h"|"--help"|"")
            show_help
            ;;
        *)
            log_error "未知命令: $1"
            show_help
            exit 1
            ;;
    esac
}

# 运行主函数
main "$@"
