#!/bin/bash

echo "停止 Prometheus 监控系统..."

# 停止服务
docker-compose down

echo "监控系统已停止！"
echo ""
echo "如果需要完全清理数据，请运行:"
echo "  docker-compose down -v"
echo "  docker volume prune"
