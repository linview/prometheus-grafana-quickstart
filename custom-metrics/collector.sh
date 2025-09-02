#!/bin/bash

# 自定义指标收集脚本
# 这个脚本收集系统信息并输出为Prometheus格式

METRICS_DIR="/etc/node-exporter/textfile_collector"
METRICS_FILE="$METRICS_DIR/custom_metrics.prom"

# 创建指标目录
mkdir -p "$METRICS_DIR"

# 收集系统信息
collect_system_info() {
    # 系统负载
    load1=$(uptime | awk -F'load average:' '{print $2}' | awk '{print $1}' | tr -d ',')
    load5=$(uptime | awk -F'load average:' '{print $2}' | awk '{print $2}' | tr -d ',')
    load15=$(uptime | awk -F'load average:' '{print $2}' | awk '{print $3}' | tr -d ',')
    
    # 磁盘使用率
    disk_usage=$(df / | tail -1 | awk '{print $5}' | tr -d '%')
    
    # 内存使用率
    mem_total=$(free | grep Mem | awk '{print $2}')
    mem_used=$(free | grep Mem | awk '{print $3}')
    mem_usage=$((mem_used * 100 / mem_total))
    
    # 进程数量
    process_count=$(ps aux | wc -l)
    
    # 网络连接数
    tcp_connections=$(netstat -an | grep ESTABLISHED | wc -l)
    
    # 输出Prometheus格式的指标
    cat > "$METRICS_FILE" << EOF
# HELP custom_system_load_1min 1分钟系统负载
# TYPE custom_system_load_1min gauge
custom_system_load_1min $load1

# HELP custom_system_load_5min 5分钟系统负载
# TYPE custom_system_load_5min gauge
custom_system_load_5min $load5

# HELP custom_system_load_15min 15分钟系统负载
# TYPE custom_system_load_15min gauge
custom_system_load_15min $load15

# HELP custom_disk_usage_percent 根分区使用率百分比
# TYPE custom_disk_usage_percent gauge
custom_disk_usage_percent $disk_usage

# HELP custom_memory_usage_percent 内存使用率百分比
# TYPE custom_memory_usage_percent gauge
custom_memory_usage_percent $mem_usage

# HELP custom_process_count 当前进程数量
# TYPE custom_process_count gauge
custom_process_count $process_count

# HELP custom_tcp_connections 当前TCP连接数
# TYPE custom_tcp_connections gauge
custom_tcp_connections $tcp_connections

# HELP custom_script_last_run 脚本最后运行时间
# TYPE custom_script_last_run gauge
custom_script_last_run $(date +%s)
EOF

    echo "指标已收集到 $METRICS_FILE"
}

# 收集应用特定指标
collect_app_metrics() {
    # 这里可以添加您的应用程序特定指标
    # 例如：检查特定服务状态、数据库连接数等
    
    # 检查Docker服务状态
    if docker info >/dev/null 2>&1; then
        docker_running=1
        docker_containers=$(docker ps -q | wc -l)
    else
        docker_running=0
        docker_containers=0
    fi
    
    # 检查特定端口是否开放
    check_port() {
        local port=$1
        if netstat -tuln | grep ":$port " >/dev/null 2>&1; then
            echo 1
        else
            echo 0
        fi
    }
    
    port_80=$(check_port 80)
    port_443=$(check_port 443)
    port_8080=$(check_port 8080)
    
    # 追加应用指标到文件
    cat >> "$METRICS_FILE" << EOF

# HELP custom_docker_running Docker服务运行状态
# TYPE custom_docker_running gauge
custom_docker_running $docker_running

# HELP custom_docker_containers 运行中的Docker容器数量
# TYPE custom_docker_containers gauge
custom_docker_containers $docker_containers

# HELP custom_port_80_open 端口80是否开放
# TYPE custom_port_80_open gauge
custom_port_80_open $port_80

# HELP custom_port_443_open 端口443是否开放
# TYPE custom_port_443_open gauge
custom_port_443_open $port_443

# HELP custom_port_8080_open 端口8080是否开放
# TYPE custom_port_8080_open gauge
custom_port_8080_open $port_8080
EOF

    echo "应用指标已收集"
}

# 主函数
main() {
    echo "开始收集自定义指标..."
    collect_system_info
    collect_app_metrics
    echo "指标收集完成！"
}

# 运行主函数
main
