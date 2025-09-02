#!/bin/bash

echo "启动 Prometheus 监控系统..."

# 检查 Docker 是否运行
if ! docker info > /dev/null 2>&1; then
    echo "错误: Docker 未运行，请先启动 Docker"
    exit 1
fi

# 创建必要的目录
mkdir -p prometheus
mkdir -p grafana/provisioning/datasources
mkdir -p grafana/provisioning/dashboards
mkdir -p grafana/dashboards

# 启动服务
echo "正在启动服务..."
docker-compose up -d

# 等待服务启动
echo "等待服务启动..."
sleep 10

# 检查服务状态
echo "检查服务状态..."
docker-compose ps

echo ""
echo "监控系统已启动！"
echo "访问地址:"
echo "  - Prometheus: http://localhost:9090"
echo "  - Grafana: http://localhost:3000 (用户名: admin, 密码: admin)"
echo "  - Node Exporter: http://localhost:9100"
echo "  - cAdvisor: http://localhost:8080"
echo ""
echo "使用以下命令查看日志:"
echo "  docker-compose logs -f [service_name]"
echo ""
echo "停止服务:"
echo "  docker-compose down"
