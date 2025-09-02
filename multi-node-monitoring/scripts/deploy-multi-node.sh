#!/bin/bash

# 多节点监控一键部署脚本
# 用于快速部署完整的多节点监控系统

set -e

# 配置变量
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$SCRIPT_DIR/../.."
MANAGE_SCRIPT="$SCRIPT_DIR/manage-nodes.sh"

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

# 显示帮助信息
show_help() {
    cat << EOF
多节点监控一键部署脚本

用法: $0 [命令] [参数]

命令:
  deploy <节点列表文件>                   从文件批量部署节点
  quick-add <节点名> <IP> [端口] [描述]   快速添加单个节点
  setup                                  初始化多节点监控系统
  status                                 显示系统状态
  help                                   显示此帮助信息

示例:
  $0 deploy nodes.txt
  $0 quick-add web-01 192.168.1.100 9100 "Web服务器1"
  $0 setup
  $0 status

节点列表文件格式 (nodes.txt):
  # 每行一个节点，格式: 节点名|IP地址|端口|描述|标签
  web-01|192.168.1.100|9100|Web服务器1|env:prod,role:web
  db-01|192.168.1.101|9100|数据库服务器1|env:prod,role:database

EOF
}

# 检查依赖
check_dependencies() {
    log_info "检查系统依赖..."
    
    local missing_deps=()
    
    # 检查必要的命令
    for cmd in docker docker-compose curl ssh scp; do
        if ! command -v $cmd >/dev/null 2>&1; then
            missing_deps+=($cmd)
        fi
    done
    
    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        log_error "缺少必要的依赖: ${missing_deps[*]}"
        log_info "请安装缺少的依赖后重试"
        exit 1
    fi
    
    log_info "✓ 系统依赖检查通过"
}

# 初始化多节点监控系统
setup_system() {
    log_info "初始化多节点监控系统..."
    
    # 检查Prometheus是否运行
    if ! docker-compose -f "$BASE_DIR/docker-compose.yml" ps prometheus | grep -q "Up"; then
        log_error "Prometheus服务未运行，请先启动监控系统"
        exit 1
    fi
    
    # 创建必要的目录和文件
    log_info "创建必要的目录和文件..."
    mkdir -p "$SCRIPT_DIR/../configs" "$SCRIPT_DIR/../templates"
    
    # 创建默认Prometheus模板
    if [[ ! -f "$SCRIPT_DIR/../templates/prometheus.yml.template" ]]; then
        log_info "创建默认Prometheus模板..."
        "$MANAGE_SCRIPT" update-prometheus
    fi
    
    # 设置脚本权限
    chmod +x "$SCRIPT_DIR"/*.sh
    
    log_info "✓ 多节点监控系统初始化完成"
}

# 从文件批量部署节点
deploy_from_file() {
    local nodes_file="$1"
    
    if [[ -z "$nodes_file" ]]; then
        log_error "请指定节点列表文件"
        show_help
        exit 1
    fi
    
    if [[ ! -f "$nodes_file" ]]; then
        log_error "节点列表文件不存在: $nodes_file"
        exit 1
    fi
    
    log_info "从文件批量部署节点: $nodes_file"
    
    local success_count=0
    local total_count=0
    
    # 读取文件并处理每个节点
    while IFS= read -r line; do
        # 跳过空行和注释行
        if [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]]; then
            continue
        fi
        
        total_count=$((total_count + 1))
        
        # 解析节点信息
        IFS='|' read -r name ip port desc tags <<< "$line"
        
        if [[ -z "$name" || -z "$ip" ]]; then
            log_warn "跳过无效行: $line"
            continue
        fi
        
        log_info "处理节点: $name ($ip:${port:-9100})"
        
        # 添加节点
        if "$MANAGE_SCRIPT" add "$name" "$ip" "${port:-9100}" "$desc" "$tags"; then
            success_count=$((success_count + 1))
            log_info "✓ 节点 $name 添加成功"
        else
            log_error "✗ 节点 $name 添加失败"
        fi
        
        echo
    done < "$nodes_file"
    
    log_info "批量部署完成: 成功 $success_count/$total_count"
    
    if [[ $success_count -gt 0 ]]; then
        log_info "更新Prometheus配置..."
        "$MANAGE_SCRIPT" update-prometheus
        
        read -p "是否重启Prometheus服务以应用新配置? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            "$MANAGE_SCRIPT" restart-prometheus
        fi
    fi
}

# 快速添加单个节点
quick_add_node() {
    local node_name="$1"
    local node_ip="$2"
    local node_port="${3:-9100}"
    local node_desc="${4:-$node_name}"
    
    if [[ -z "$node_name" || -z "$node_ip" ]]; then
        log_error "节点名和IP地址不能为空"
        show_help
        exit 1
    fi
    
    log_info "快速添加节点: $node_name ($node_ip:${node_port})"
    
    # 添加节点
    if "$MANAGE_SCRIPT" add "$node_name" "$node_ip" "$node_port" "$node_desc"; then
        log_info "✓ 节点添加成功"
        
        # 询问是否更新配置
        read -p "是否立即更新Prometheus配置? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            "$MANAGE_SCRIPT" update-prometheus
            
            read -p "是否重启Prometheus服务? (y/N): " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                "$MANAGE_SCRIPT" restart-prometheus
            fi
        fi
    else
        log_error "✗ 节点添加失败"
        exit 1
    fi
}

# 显示系统状态
show_system_status() {
    log_info "多节点监控系统状态"
    echo "========================"
    
    # 检查Prometheus状态
    if docker-compose -f "$BASE_DIR/docker-compose.yml" ps prometheus | grep -q "Up"; then
        echo -e "Prometheus: ${GREEN}运行中${NC}"
    else
        echo -e "Prometheus: ${RED}未运行${NC}"
    fi
    
    # 检查Grafana状态
    if docker-compose -f "$BASE_DIR/docker-compose.yml" ps grafana | grep -q "Up"; then
        echo -e "Grafana: ${GREEN}运行中${NC}"
    else
        echo -e "Grafana: ${RED}未运行${NC}"
    fi
    
    echo ""
    
    # 显示节点状态
    "$MANAGE_SCRIPT" status
    
    echo ""
    echo "访问地址:"
    echo "  Prometheus: http://localhost:9090"
    echo "  Grafana: http://localhost:3000 (admin/admin)"
}

# 创建示例节点列表文件
create_sample_nodes_file() {
    local sample_file="sample-nodes.txt"
    
    log_info "创建示例节点列表文件: $sample_file"
    
    cat > "$sample_file" << 'EOF'
# 示例节点列表文件
# 格式: 节点名|IP地址|端口|描述|标签
# 请根据实际情况修改以下内容

# Web服务器
web-server-01|192.168.1.100|9100|Web服务器1|env:prod,role:web
web-server-02|192.168.1.101|9100|Web服务器2|env:prod,role:web

# 数据库服务器
db-master|192.168.1.200|9100|主数据库|env:prod,role:database,master
db-slave|192.168.1.201|9100|从数据库|env:prod,role:database,slave

# 应用服务器
app-server-01|192.168.1.300|9100|应用服务器1|env:prod,role:application
app-server-02|192.168.1.301|9100|应用服务器2|env:prod,role:application

# 缓存服务器
redis-01|192.168.1.400|9100|Redis缓存1|env:prod,role:cache
redis-02|192.168.1.401|9100|Redis缓存2|env:prod,role:cache
EOF

    log_info "示例文件已创建: $sample_file"
    log_info "请根据实际情况修改IP地址和描述信息"
}

# 主函数
main() {
    case "${1:-}" in
        "deploy")
            deploy_from_file "$2"
            ;;
        "quick-add")
            quick_add_node "$2" "$3" "$4" "$5"
            ;;
        "setup")
            setup_system
            ;;
        "status")
            show_system_status
            ;;
        "create-sample")
            create_sample_nodes_file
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
