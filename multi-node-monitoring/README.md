# 🚀 多节点监控系统使用指南

这是一个完整的 Prometheus 多节点监控解决方案，可以轻松管理多个服务器节点的监控。

## 📁 目录结构

```
multi-node-monitoring/
├── scripts/                          # 脚本目录
│   ├── install-node-exporter.sh      # 新节点安装脚本
│   ├── manage-nodes.sh               # 节点管理脚本
│   └── deploy-multi-node.sh          # 一键部署脚本
├── configs/                          # 配置文件目录
│   └── nodes.conf                    # 节点配置文件
├── templates/                        # 模板文件目录
│   └── prometheus.yml.template       # Prometheus配置模板
└── README.md                         # 本说明文档
```

## 🎯 快速开始

### **1. 初始化系统**

```bash
cd multi-node-monitoring
./scripts/deploy-multi-node.sh setup
```

### **2. 添加第一个监控节点**

```bash
# 快速添加节点
./scripts/deploy-multi-node.sh quick-add web-01 192.168.1.100 9100 "Web服务器1"

# 或者使用管理脚本
./scripts/manage-nodes.sh add web-01 192.168.1.100 9100 "Web服务器1" "env:prod,role:web"
```

### **3. 查看系统状态**

```bash
./scripts/deploy-multi-node.sh status
```

## 🔧 详细使用方法

### **节点管理脚本 (manage-nodes.sh)**

#### **添加新节点**
```bash
# 基本用法
./scripts/manage-nodes.sh add <节点名> <IP地址> [端口] [描述] [标签]

# 示例
./scripts/manage-nodes.sh add web-server-01 192.168.1.100 9100 "Web服务器1" "env:prod,role:web"
./scripts/manage-nodes.sh add db-server-01 192.168.1.101 9100 "数据库服务器1" "env:prod,role:database"
```

#### **删除节点**
```bash
./scripts/manage-nodes.sh remove <节点名>

# 示例
./scripts/manage-nodes.sh remove web-server-01
```

#### **列出所有节点**
```bash
./scripts/manage-nodes.sh list
```

#### **检查节点状态**
```bash
# 检查所有节点状态
./scripts/manage-nodes.sh status

# 测试特定节点
./scripts/manage-nodes.sh test <节点名>
```

#### **更新Prometheus配置**
```bash
./scripts/manage-nodes.sh update-prometheus
```

#### **重启Prometheus服务**
```bash
./scripts/manage-nodes.sh restart-prometheus
```

#### **远程安装Node Exporter**
```bash
./scripts/manage-nodes.sh install <节点名> <SSH连接信息>

# 示例
./scripts/manage-nodes.sh install web-01 user@192.168.1.100
```

### **一键部署脚本 (deploy-multi-node.sh)**

#### **从文件批量部署**
```bash
# 创建示例节点列表文件
./scripts/deploy-multi-node.sh create-sample

# 编辑 sample-nodes.txt 文件，修改IP地址和描述

# 批量部署
./scripts/deploy-multi-node.sh deploy sample-nodes.txt
```

#### **快速添加单个节点**
```bash
./scripts/deploy-multi-node.sh quick-add <节点名> <IP> [端口] [描述]

# 示例
./scripts/deploy-multi-node.sh quick-add web-01 192.168.1.100 9100 "Web服务器1"
```

#### **查看系统状态**
```bash
./scripts/deploy-multi-node.sh status
```

## 📋 节点配置文件格式

### **配置文件位置**
```
configs/nodes.conf
```

### **配置格式**
```
NODE_NAME|NODE_IP|NODE_PORT|NODE_DESCRIPTION|NODE_TAGS
```

### **配置示例**
```bash
# Web服务器
web-server-01|192.168.1.100|9100|Web服务器1|env:prod,role:web
web-server-02|192.168.1.101|9100|Web服务器2|env:prod,role:web

# 数据库服务器
db-master|192.168.1.200|9100|主数据库|env:prod,role:database,master
db-slave|192.168.1.201|9100|从数据库|env:prod,role:database,slave

# 应用服务器
app-server-01|192.168.1.300|9100|应用服务器1|env:prod,role:application
```

### **标签说明**
- `env:prod` - 环境标签
- `role:web` - 角色标签
- `master` - 主从标签
- 多个标签用逗号分隔

## 🖥️ 新节点安装流程

### **方法1: 自动安装 (推荐)**

1. **准备SSH连接**
   ```bash
   # 确保SSH密钥已配置
   ssh-copy-id user@new-server-ip
   ```

2. **远程安装**
   ```bash
   ./scripts/manage-nodes.sh install new-server-01 user@192.168.1.200
   ```

3. **添加到监控系统**
   ```bash
   ./scripts/manage-nodes.sh add new-server-01 192.168.1.200 9100 "新服务器" "env:prod,role:app"
   ```

### **方法2: 手动安装**

1. **在新节点上下载安装脚本**
   ```bash
   wget https://raw.githubusercontent.com/your-repo/prometheus-deployment/main/multi-node-monitoring/scripts/install-node-exporter.sh
   ```

2. **执行安装**
   ```bash
   chmod +x install-node-exporter.sh
   sudo ./install-node-exporter.sh
   ```

3. **添加到监控系统**
   ```bash
   ./scripts/manage-nodes.sh add new-server-01 192.168.1.200 9100 "新服务器"
   ```

## 🔍 监控指标查看

### **在Prometheus中查看**
1. 访问 http://localhost:9090
2. 在查询框中输入指标名称
3. 使用标签过滤特定节点

### **常用查询示例**
```promql
# 查看所有节点状态
up

# 查看特定节点的CPU使用率
100 - (avg by (instance) (irate(node_cpu_seconds_total{mode="idle",instance="web-server-01"}[5m])) * 100)

# 查看所有Web服务器的内存使用率
(node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) / node_memory_MemTotal_bytes * 100

# 按环境分组查看磁盘使用率
(node_filesystem_size_bytes - node_filesystem_free_bytes) / node_filesystem_size_bytes * 100
```

### **在Grafana中查看**
1. 访问 http://localhost:3000 (admin/admin)
2. 创建新的仪表板
3. 添加面板，使用上述查询语句
4. 使用标签进行分组和过滤

## 🚨 故障排除

### **常见问题**

#### **1. 节点无法连接**
```bash
# 检查节点状态
./scripts/manage-nodes.sh test <节点名>

# 检查网络连通性
ping <节点IP>
telnet <节点IP> 9100
```

#### **2. Prometheus配置更新失败**
```bash
# 检查配置文件语法
promtool check config prometheus/prometheus.yml

# 手动重启服务
docker-compose restart prometheus
```

#### **3. 新节点安装失败**
```bash
# 检查SSH连接
ssh user@new-server-ip

# 检查依赖
sudo systemctl status docker
```

### **日志查看**
```bash
# 查看Prometheus日志
docker-compose logs prometheus

# 查看Node Exporter日志 (在新节点上)
sudo journalctl -u node_exporter -f
```

## 📊 监控最佳实践

### **1. 节点命名规范**
- 使用有意义的名称：`web-server-01`, `db-master`
- 包含环境信息：`prod-web-01`, `dev-db-01`
- 避免特殊字符和空格

### **2. 标签使用**
- 环境标签：`env:prod`, `env:dev`, `env:test`
- 角色标签：`role:web`, `role:database`, `role:cache`
- 区域标签：`region:us-east`, `region:us-west`
- 业务标签：`business:core`, `business:auxiliary`

### **3. 监控策略**
- 设置合理的抓取间隔：生产环境15s，测试环境30s
- 配置告警规则：CPU > 80%, 内存 > 85%, 磁盘 > 90%
- 定期检查节点健康状态

### **4. 安全考虑**
- 使用防火墙限制访问端口9100
- 配置SSH密钥认证
- 定期更新Node Exporter版本
- 监控异常访问日志

## 🔄 维护和更新

### **定期维护任务**
```bash
# 每周检查所有节点状态
./scripts/manage-nodes.sh status

# 每月更新Node Exporter版本
# 编辑 install-node-exporter.sh 中的版本号

# 定期备份配置文件
cp configs/nodes.conf configs/nodes.conf.backup.$(date +%Y%m%d)
```

### **版本升级**
1. 备份当前配置
2. 更新安装脚本中的版本号
3. 在测试环境验证
4. 逐步升级生产环境节点

## 📚 扩展功能

### **1. 添加自定义指标**
- 使用文本文件收集器
- 编写自定义收集脚本
- 配置定时任务

### **2. 集成其他Exporter**
- MySQL Exporter
- Redis Exporter
- Nginx Exporter
- 自定义应用Exporter

### **3. 告警配置**
- 配置Alertmanager
- 设置告警规则
- 配置通知渠道

## 🆘 获取帮助

### **查看帮助信息**
```bash
./scripts/manage-nodes.sh help
./scripts/deploy-multi-node.sh help
```

### **检查脚本权限**
```bash
chmod +x scripts/*.sh
```

### **查看脚本日志**
```bash
# 启用调试模式
bash -x scripts/manage-nodes.sh list
```

---

**注意**: 在生产环境中使用前，请先在测试环境验证所有功能，确保配置正确和安全。
