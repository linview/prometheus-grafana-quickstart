# Prometheus + Grafana 监控系统

这是一个完整的系统监控解决方案，使用 Docker Compose 部署 Prometheus、Grafana、Node Exporter 和 cAdvisor 来监控您的系统指标。

## 组件说明

- **Prometheus**: 时序数据库，用于收集和存储监控指标
- **Grafana**: 数据可视化平台，用于展示监控数据
- **Node Exporter**: 收集主机系统指标（CPU、内存、磁盘、网络等）
- **cAdvisor**: 收集容器和Docker相关指标
- **Blackbox Exporter**: 外部监控工具（当前已注释，可选择性启用）

## 快速开始

### 前置要求

- Docker 和 Docker Compose 已安装
- 确保端口 9090, 3000, 9100, 8080 未被占用

### 启动监控系统

```bash
# 给启动脚本执行权限
chmod +x start.sh

# 启动服务
./start.sh
```

### 访问服务

- **Prometheus**: http://localhost:9090
- **Grafana**: http://localhost:3000 (用户名: admin, 密码: admin)
- **Node Exporter**: http://localhost:9100
- **cAdvisor**: http://localhost:8080

### 停止服务

```bash
./stop.sh
```

## 手动操作

### 启动服务
```bash
docker-compose up -d
```

### 查看服务状态
```bash
docker-compose ps
```

### 查看日志
```bash
# 查看所有服务日志
docker-compose logs -f

# 查看特定服务日志
docker-compose logs -f prometheus
docker-compose logs -f grafana
docker-compose logs -f node-exporter
docker-compose logs -f cadvisor
```

### 停止服务
```bash
docker-compose down
```

### 完全清理（包括数据）
```bash
docker-compose down -v
docker volume prune
```

## 监控指标

### 系统指标 (Node Exporter)
- CPU 使用率
- 内存使用率
- 磁盘使用率
- 网络流量
- 系统负载
- 进程数量

### 容器指标 (cAdvisor)
- 容器 CPU 使用率
- 容器内存使用率
- 容器网络统计
- 容器文件系统统计

## 当前配置状态

### 已启用的服务
- ✅ **Prometheus**: 核心监控数据库
- ✅ **Grafana**: 数据可视化界面
- ✅ **Node Exporter**: 系统指标收集
- ✅ **cAdvisor**: 容器指标收集

### 已注释的服务（可选择性启用）
- 🔒 **Blackbox Exporter**: 外部监控工具
- 🔒 **Redis Exporter**: Redis监控
- 🔒 **MySQL Exporter**: MySQL监控
- 🔒 **Nginx Exporter**: Nginx监控

## 自定义配置

### 启用 Blackbox Exporter

如果需要外部监控功能，可以取消注释相关配置：

1. **在 `docker-compose.yml` 中启用服务**:
   ```yaml
   blackbox-exporter:
     image: prom/blackbox-exporter:latest
     container_name: blackbox-exporter
     ports:
       - "9115:9115"
     volumes:
       - ./blackbox/blackbox.yml:/etc/blackbox_exporter/blackbox.yml
     restart: unless-stopped
     networks:
       - monitoring
   ```

2. **在 `prometheus/prometheus.yml` 中启用监控目标**:
   ```yaml
   - job_name: 'blackbox-http'
     metrics_path: /probe
     params:
       module: [http_2xx]
     static_configs:
       - targets:
         - http://localhost:3000  # Grafana
         - http://localhost:9090  # Prometheus
     relabel_configs:
       - source_labels: [__address__]
         target_label: __param_target
       - source_labels: [__param_target]
         target_label: instance
       - target_label: __address__
         replacement: blackbox-exporter:9115
   ```

3. **重启服务**:
   ```bash
   docker-compose down
   docker-compose up -d
   ```

### 添加新的监控目标

编辑 `prometheus/prometheus.yml` 文件，在 `scrape_configs` 部分添加新的 job：

```yaml
- job_name: 'my-application'
  static_configs:
    - targets: ['localhost:8080']
  scrape_interval: 30s
```

### 修改 Grafana 仪表板

1. 在 Grafana 中创建新的仪表板
2. 导出为 JSON 格式
3. 保存到 `grafana/dashboards/` 目录

### 修改数据保留时间

在 `docker-compose.yml` 中修改 Prometheus 的 `--storage.tsdb.retention.time` 参数：

```yaml
- '--storage.tsdb.retention.time=7d'  # 保留7天数据
```

## 故障排除

### 常见问题

1. **端口被占用**
   ```bash
   # 查看端口占用
   lsof -i :9090
   lsof -i :3000
   ```

2. **权限问题**
   ```bash
   # 确保脚本有执行权限
   chmod +x *.sh
   ```

3. **服务启动失败**
   ```bash
   # 查看详细日志
   docker-compose logs [service_name]
   ```

### 重置系统

如果需要完全重置监控系统：

```bash
# 停止所有服务
docker-compose down

# 删除所有数据卷
docker-compose down -v

# 清理未使用的卷
docker volume prune

# 重新启动
./start.sh
```

## 安全注意事项

- 默认的 Grafana 密码是 `admin/admin`，建议在生产环境中修改
- 监控系统暴露在本地网络，请确保网络安全
- 考虑使用反向代理和SSL证书保护Web界面

## 扩展功能

### 添加告警规则

1. 创建告警规则文件
2. 在 `prometheus/prometheus.yml` 中引用
3. 配置告警管理器

### 集成其他监控目标

- 数据库监控 (MySQL, PostgreSQL, Redis)
- 应用性能监控 (APM)
- 日志聚合 (ELK Stack)

### 多节点监控

如需监控多个服务器节点，请参考 `multi-node-monitoring/` 目录中的配置和脚本。

## 支持

如果遇到问题，请检查：
1. Docker 服务状态
2. 容器日志
3. 网络连接
4. 配置文件语法

## 文件结构

```
prometheus-deployment/
├── docker-compose.yml              # Docker Compose配置文件
├── prometheus/
│   └── prometheus.yml             # Prometheus配置文件
├── grafana/
│   ├── provisioning/              # Grafana配置目录
│   │   ├── datasources/          # 数据源配置
│   │   └── dashboards/           # 仪表板配置
│   └── dashboards/               # 仪表板文件
├── blackbox/                      # Blackbox Exporter配置（可选）
│   └── blackbox.yml
├── multi-node-monitoring/         # 多节点监控配置
├── start.sh                       # 启动脚本
├── stop.sh                        # 停止脚本
└── README.md                      # 本说明文档
```
