# 📊 Prometheus 监控指标配置指南

## 🎯 监控指标类型

### 1. **系统级指标 (Node Exporter)**
- **CPU指标**: `node_cpu_seconds_total`, `node_cpu_frequency_hertz`
- **内存指标**: `node_memory_MemTotal_bytes`, `node_memory_MemAvailable_bytes`
- **磁盘指标**: `node_filesystem_size_bytes`, `node_filesystem_free_bytes`
- **网络指标**: `node_network_receive_bytes_total`, `node_network_transmit_bytes_total`
- **进程指标**: `node_procs_running`, `node_procs_blocked`

### 2. **容器指标 (cAdvisor)**
- **容器CPU**: `container_cpu_usage_seconds_total`
- **容器内存**: `container_memory_usage_bytes`
- **容器网络**: `container_network_receive_bytes_total`
- **容器文件系统**: `container_fs_usage_bytes`

### 3. **应用指标 (自定义)**
- **服务状态**: 服务是否运行
- **响应时间**: API响应时间
- **错误率**: 错误请求数量
- **业务指标**: 用户数量、订单数量等

## 🔧 添加新监控目标

### **步骤1: 修改 prometheus.yml**

```yaml
scrape_configs:
  - job_name: 'my-application'
    static_configs:
      - targets: ['localhost:8080']
    scrape_interval: 30s
    metrics_path: /metrics
    scrape_timeout: 10s
    # 添加标签
    relabel_configs:
      - source_labels: [__address__]
        target_label: instance
        regex: '([^:]+)(?::\d+)?'
        replacement: '${1}'
```

### **步骤2: 在 docker-compose.yml 中添加服务**

```yaml
my-app-exporter:
  image: your-exporter-image:latest
  container_name: my-app-exporter
  ports:
    - "8080:8080"
  environment:
    - APP_ENDPOINT=http://your-app:3000
  restart: unless-stopped
  networks:
    - monitoring
```

### **步骤3: 重启服务**

```bash
docker-compose down
docker-compose up -d
```

## 📝 创建自定义指标

### **方法1: 使用文本文件收集器**

1. **创建收集脚本** (已创建: `custom-metrics/collector.sh`)
2. **设置定时任务** (已创建: `setup-cron.sh`)
3. **指标格式**:

```bash
# HELP metric_name 指标描述
# TYPE metric_name gauge
metric_name{label="value"} 123.45
```

### **方法2: 使用 Pushgateway**

```yaml
# 在 docker-compose.yml 中添加
pushgateway:
  image: prom/pushgateway:latest
  container_name: pushgateway
  ports:
    - "9091:9091"
  restart: unless-stopped
  networks:
    - monitoring
```

**推送指标**:
```bash
echo "my_metric 42" | curl --data-binary @- http://localhost:9091/metrics/job/my_job
```

## 🎨 创建 Grafana 仪表板

### **步骤1: 在 Grafana 中创建仪表板**

1. 访问 http://localhost:3000
2. 登录 (admin/admin)
3. 点击 "+" → "Dashboard"
4. 添加面板

### **步骤2: 配置查询**

**CPU使用率**:
```
100 - (avg by (instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
```

**内存使用率**:
```
(node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) / node_memory_MemTotal_bytes * 100
```

**磁盘使用率**:
```
(node_filesystem_size_bytes - node_filesystem_free_bytes) / node_filesystem_size_bytes * 100
```

### **步骤3: 导出仪表板**

1. 在仪表板设置中点击 "Export"
2. 保存为 JSON 文件
3. 放到 `grafana/dashboards/` 目录

## 🚨 设置告警规则

### **创建告警规则文件**

```yaml
# rules/alerts.yml
groups:
  - name: system_alerts
    rules:
      - alert: HighCPUUsage
        expr: 100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 80
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "高CPU使用率"
          description: "实例 {{ $labels.instance }} CPU使用率超过80%"

      - alert: HighMemoryUsage
        expr: (node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) / node_memory_MemTotal_bytes * 100 > 85
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "高内存使用率"
          description: "实例 {{ $labels.instance }} 内存使用率超过85%"
```

### **在 prometheus.yml 中引用**

```yaml
rule_files:
  - "rules/alerts.yml"
```

## 🔍 常用监控查询

### **系统性能查询**

```promql
# 系统负载
node_load1
node_load5
node_load15

# CPU使用率
100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# 内存使用率
(node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) / node_memory_MemTotal_bytes * 100

# 磁盘使用率
(node_filesystem_size_bytes - node_filesystem_free_bytes) / node_filesystem_size_bytes * 100

# 网络流量
rate(node_network_receive_bytes_total[5m])
rate(node_network_transmit_bytes_total[5m])
```

### **容器监控查询**

```promql
# 容器CPU使用率
rate(container_cpu_usage_seconds_total{name!=""}[5m])

# 容器内存使用率
container_memory_usage_bytes{name!=""} / container_spec_memory_limit_bytes{name!=""} * 100

# 运行中的容器数量
count(container_cpu_usage_seconds_total{name!=""})
```

## 🛠️ 故障排除

### **常见问题**

1. **指标不显示**
   - 检查目标是否可达
   - 验证metrics端点
   - 查看Prometheus日志

2. **数据延迟**
   - 调整scrape_interval
   - 检查网络延迟
   - 验证目标性能

3. **内存使用过高**
   - 调整数据保留时间
   - 减少scrape目标
   - 优化查询

### **调试命令**

```bash
# 检查Prometheus状态
curl http://localhost:9090/api/v1/targets

# 检查特定指标
curl http://localhost:9090/api/v1/query?query=up

# 查看配置
curl http://localhost:9090/api/v1/status/config

# 检查目标健康状态
curl http://localhost:9090/api/v1/targets
```

## 📚 扩展资源

- [Prometheus 官方文档](https://prometheus.io/docs/)
- [Grafana 文档](https://grafana.com/docs/)
- [Node Exporter 指标](https://github.com/prometheus/node_exporter)
- [cAdvisor 指标](https://github.com/google/cadvisor)
