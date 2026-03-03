# OpenClaw 备份系统 v2.0

> 完整、可靠、自动化的灾备备份解决方案

---

## 📋 目录

- [功能特性](#-功能特性)
- [备份内容](#-备份内容)
- [备份策略](#-备份策略)
- [快速开始](#-快速开始)
- [脚本说明](#-脚本说明)
- [故障处理](#-故障处理)

---

## ✨ 功能特性

### 核心功能

| 功能 | 说明 | 状态 |
|------|------|------|
| 完整备份 | 备份所有关键文件（配置、人格、记忆、技能、凭证） | ✅ |
| 失败重试 | 上传失败自动重试 3 次，间隔 60 秒 | ✅ |
| 备份验证 | 自动验证 tar 包完整性 | ✅ |
| 恢复测试 | 每月自动测试备份可恢复性 | ✅ |
| 双通道通知 | Telegram + 小米音箱语音告警 | ✅ |
| NAS 清理 | 自动清理过期备份（30 天/12 周/12 月） | ✅ |
| 配置变化检测 | 只在配置真正变化时备份 | ✅ |

### 备份类型

| 类型 | 频率 | 时间 | 保留策略 | 存储位置 |
|------|------|------|----------|----------|
| 本地配置 | 变化时 | - | 最近 10 个 | `backup/monitor/backups/` |
| 本地完整 | 每天 | 3:00 AM | 最近 7 天 | `backup/local_daily/` |
| NAS 日备 | 每天 | 3:00 AM | 30 天 | `/daily/YYYY-MM-DD/` |
| NAS 周备 | 每周日 | 3:30 AM | 12 周 | `/weekly/YYYY-Www/` |
| NAS 月备 | 每月 1 日 | 4:00 AM | 12 月 | `/monthly/YYYY-MM/` |

---

## 📦 备份内容

### 1. 核心配置
```
openclaw.json                    # 主配置文件
credentials/                     # 凭证目录（完整备份）
```

### 2. 人格特征文件
```
SOUL.md                          # 助手灵魂文件
USER.md                          # 用户信息
AGENTS.md                        # 助手工作指南
IDENTITY.md                      # 身份定义
TOOLS.md                         # 工具配置
HEARTBEAT.md                     # 心跳检查项
MEMORY.md                        # 长期记忆
TODO.md                          # 任务清单
```

### 3. 记忆系统
```
memory/*.md                      # 所有记忆文件（每日笔记）
memory-db/                       # 向量数据库（会话历史）
```

### 4. 自定义技能
```
~/.agents/skills/                # 所有自定义技能（排除.git）
```

### 5. 插件配置
```
~/.openclaw/plugins/             # 插件配置
```

### 6. 系统配置
```
systemd/openclaw.service         # Gateway 服务
systemd/xiaomi-notify.service    # 小米音箱通知服务
crontab.txt                      # 定时任务配置
network.txt                      # 网络配置（IP、网关、DNS）
```

### 7. 备份脚本自身
```
backup_scripts/                  # 备份系统自身（排除日志和大文件）
```

---

## 🗓️ 备份策略

### 定时任务 (Crontab)

```bash
# 监控任务（每 5 分钟）
*/5 * * * * monitor.sh           # 检查 Gateway + 配置变化
*/5 * * * * monitor-standalone.sh # 独立监控（冗余保护）

# 备份任务
0 3 * * * backup.sh daily        # 每天 3:00 AM 日备份
30 3 * * 0 backup-weekly.sh      # 每周日 3:30 AM 周备份
0 4 1 * * backup-monthly.sh      # 每月 1 日 4:00 AM 月备份

# 维护任务
0 5 * * 0 cleanup-nas.sh         # 每周日 5:00 AM 清理 NAS
0 6 1 * * test-restore.sh        # 每月 1 日 6:00 AM 恢复测试
```

### 保留策略

| 备份类型 | 位置 | 保留时间 | 自动清理 |
|----------|------|----------|----------|
| 本地配置 | `backup/monitor/backups/` | 最近 10 个 | ✅ |
| 本地完整 | `backup/local_daily/` | 最近 7 天 | ✅ |
| NAS 日备 | `/daily/` | 30 天 | ✅ |
| NAS 周备 | `/weekly/` | 12 周 | ✅ |
| NAS 月备 | `/monthly/` | 12 月 | ✅ |

---

## 🚀 快速开始

### 手动备份

```bash
# 本地备份（不上传 NAS）
bash ~/.openclaw/workspace/backup/backup.sh local

# 日备份（上传 NAS）
bash ~/.openclaw/workspace/backup/backup.sh daily
```

### 查看备份状态

```bash
# 查看备份日志
cat ~/.openclaw/workspace/backup/disaster_recovery/backup_log.txt

# 查看本地备份
ls -lh ~/.openclaw/workspace/backup/local_daily/

# 查看配置备份
ls -lh ~/.openclaw/workspace/backup/monitor/backups/
```

### 测试恢复

```bash
# 测试最新备份的可恢复性
bash ~/.openclaw/workspace/backup/test-restore.sh
```

### 清理 NAS

```bash
# 手动清理过期备份
bash ~/.openclaw/workspace/backup/cleanup-nas.sh
```

---

## 📜 脚本说明

### 主备份脚本 (backup.sh)

```bash
# 用法
bash backup.sh [类型]

# 类型
- local  : 本地备份（不上传 NAS）
- daily  : 日备份（上传到 /daily/）
- weekly : 周备份（上传到 /weekly/）
- monthly: 月备份（上传到 /monthly/）
```

**功能**:
1. 收集所有备份文件
2. 打包成 tar.gz
3. 计算 MD5
4. 验证备份包完整性
5. 上传到 NAS（如果是 daily/weekly/monthly）
6. 失败重试（最多 3 次）
7. 发送通知（失败时）

---

### 监控脚本 (monitor.sh)

**功能**:
- 每 5 分钟检查 Gateway 状态
- 检测配置变化（MD5 对比）
- 只在配置真正变化时触发备份
- 避免冗余备份

---

### 通知脚本 (notify.sh)

**功能**:
- Telegram 通知
- 小米音箱语音通知
- 双通道同时发送

**命令**:
```bash
notify.sh test              # 测试通知
notify.sh gateway_down      # Gateway 故障通知
notify.sh backup_failed     # 备份失败通知
notify.sh send "消息"       # 自定义消息
```

---

### 恢复测试脚本 (test-restore.sh)

**功能**:
- 解压最新备份
- 验证关键文件完整性
- 报告缺失文件
- 自动清理测试目录

**运行频率**: 每月 1 日自动执行

---

### NAS 清理脚本 (cleanup-nas.sh)

**功能**:
- 清理 30 天前的日备份
- 清理 12 周前的周备份
- 清理 12 月前的月备份

**运行频率**: 每周日自动执行

---

## 🚨 故障处理

### 备份失败

**现象**: 备份日志显示"失败 (重试 3 次)"

**排查步骤**:
```bash
# 1. 检查 NAS 连接
ping -c 3 192.168.10.6

# 2. 测试 FTP 连接
lftp -u openclaw,TqleHG 192.168.10.6 -e "ls; bye"

# 3. 查看备份日志
tail -20 ~/.openclaw/workspace/backup/disaster_recovery/backup_log.txt

# 4. 手动重试备份
bash ~/.openclaw/workspace/backup/backup.sh daily
```

---

### 配置变化但未备份

**现象**: 配置修改了，但没有触发备份

**排查步骤**:
```bash
# 1. 检查监控日志
tail -20 ~/.openclaw/workspace/backup/monitor/monitor.log

# 2. 检查状态文件
cat ~/.openclaw/workspace/backup/monitor/.last_backup_md5

# 3. 手动触发备份
bash ~/.openclaw/workspace/backup/backup.sh local
```

---

### 恢复测试失败

**现象**: test-restore.sh 报告文件缺失

**排查步骤**:
```bash
# 1. 查看测试日志
cat ~/.openclaw/workspace/backup/disaster_recovery/test_log.txt

# 2. 手动测试备份
tar -tzf ~/.openclaw/workspace/backup/local_daily/openclaw_backup_*.tar.gz

# 3. 检查备份脚本配置
cat ~/.openclaw/workspace/backup/backup.sh | grep -A5 "备份内容"
```

---

## 📊 日志位置

| 日志 | 路径 |
|------|------|
| 备份日志 | `backup/disaster_recovery/backup_log.txt` |
| 监控日志 | `backup/monitor/monitor.log` |
| 独立监控 | `backup/monitor-standalone.log` |
| 清理日志 | `backup/disaster_recovery/cleanup_log.txt` |
| 测试日志 | `backup/disaster_recovery/test_log.txt` |
| 通知脚本 | `backup/notify.sh` (无日志) |

---

## 🔧 配置修改

### 修改 NAS 地址

编辑 `backup.sh`:
```bash
NAS_HOST="192.168.10.6"  # 修改为你的 NAS IP
NAS_USER="openclaw"      # 修改为你的用户名
NAS_PASS="TqleHG"        # 修改为你的密码
```

### 修改备份时间

编辑 crontab:
```bash
crontab -e
# 修改备份任务的时间
```

### 修改保留策略

编辑 `cleanup-nas.sh`:
```bash
DAYS_TO_KEEP=30     # 日备份保留天数
WEEKS_TO_KEEP=12    # 周备份保留周数
MONTHS_TO_KEEP=12   # 月备份保留月数
```

---

## 📝 版本历史

### v2.0 (2026-03-03)
- ✅ 完整备份所有内容（人格、记忆、技能、凭证）
- ✅ 失败重试机制（3 次）
- ✅ 备份验证（tar 完整性）
- ✅ 恢复测试（每月自动）
- ✅ 双通道通知（Telegram + 小米音箱）
- ✅ NAS 清理（自动过期）
- ✅ 配置变化检测（避免冗余）

### v1.0 (旧版)
- 基础备份功能
- 仅备份 openclaw.json 和少量文件
- 无重试机制
- 无验证机制

---

*最后更新：2026-03-03*
