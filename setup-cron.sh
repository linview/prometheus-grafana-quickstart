#!/bin/bash

# 设置定时任务来收集自定义指标

echo "设置自定义指标收集定时任务..."

# 获取脚本的绝对路径
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COLLECTOR_SCRIPT="$SCRIPT_DIR/custom-metrics/collector.sh"

# 给收集脚本添加执行权限
chmod +x "$COLLECTOR_SCRIPT"

# 创建cron任务（每5分钟执行一次）
CRON_JOB="*/5 * * * * $COLLECTOR_SCRIPT"

# 检查是否已经存在相同的cron任务
if crontab -l 2>/dev/null | grep -q "$COLLECTOR_SCRIPT"; then
    echo "定时任务已存在，跳过创建"
else
    # 添加新的cron任务
    (crontab -l 2>/dev/null; echo "$CRON_JOB") | crontab -
    echo "已创建定时任务：每5分钟收集一次指标"
fi

# 显示当前的cron任务
echo "当前的cron任务："
crontab -l

echo ""
echo "定时任务设置完成！"
echo "指标将每5分钟自动收集一次"
echo ""
echo "手动测试指标收集："
echo "  $COLLECTOR_SCRIPT"
echo ""
echo "查看收集的指标："
echo "  cat /etc/node-exporter/textfile_collector/custom_metrics.prom"
