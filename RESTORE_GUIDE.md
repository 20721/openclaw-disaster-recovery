# OpenClaw 灾难恢复指南

## 📋 概述

`restore.sh` 是一个完整的灾难恢复脚本，可以在全新 Ubuntu 系统上一键恢复所有 OpenClaw 配置、技能、记忆和人格特征。

## 🔧 使用方法

### 1. 获取备份文件

从 NAS 或本地获取最新的备份文件：
```bash
# 从 NAS 下载（如果 NAS 可访问）
lftp -u openclaw,TqleHG 192.168.10.6 -e "cd /openclaw/OpenClaw_Main/disaster_recovery/daily/$(date +%Y-%m-%d); get openclaw_backup_*.tar.gz; bye"

# 或从本地备份目录
cp ~/.openclaw/workspace/backup/local_daily/openclaw_backup_*.tar.gz ./
```

### 2. 运行恢复脚本

```bash
# 赋予执行权限
chmod +x restore.sh

# 执行恢复
sudo ./restore.sh openclaw_backup_2026-03-03_211826.tar.gz
```

### 3. 交互式配置

脚本会引导你完成以下步骤：

#### 阶段 1: 系统准备
- ✅ 检查 Ubuntu 版本和硬件
- ✅ 开启 SSH 远程访问
- ✅ 禁止系统休眠
- ✅ 更新系统到最新
- ✅ 安装所需依赖

#### 阶段 2: 部署 OpenClaw
- ✅ 检查是否已安装 OpenClaw
- ✅ 提供多种安装方式选择
- ✅ 验证安装成功
- ✅ 停止 Gateway 准备恢复

#### 阶段 3: 环境检查
- ✅ 验证备份文件完整性
- ✅ 检查系统目录结构
- ✅ 对比备份与系统目录
- ✅ 自动调整配置路径

#### 阶段 4: 执行恢复
- ✅ 恢复 OpenClaw 主配置
- ✅ 恢复人格特征文件 (SOUL.md, USER.md, AGENTS.md, IDENTITY.md)
- ✅ 恢复记忆系统 (记忆文件 + 向量数据库)
- ✅ 恢复自定义技能
- ✅ 恢复凭证目录
- ✅ 恢复系统配置 (systemd + crontab)

#### 阶段 5: 验证与配置
- ✅ 检查 OpenClaw 版本更新
- ✅ 用户选择是否更新
- ✅ 检查启动项加载状态
- ✅ 用户确认是否保持开启
- ✅ 询问是否启动 Gateway
- ✅ 选择是否运行初始配置向导

#### 阶段 6: 完成报告
- ✅ 生成详细恢复报告
- ✅ 发送完成通知 (Telegram + 小米音箱)
- ✅ 提供后续操作指南

## ⚠️ 注意事项

### 安全警告
- **在生产系统上测试前，请先在虚拟机或测试环境中验证**
- **恢复脚本会修改系统配置，包括 SSH、systemd、crontab 等**
- **确保备份文件来自可信来源**

### 兼容性
- **支持 Ubuntu 22.04/24.04**
- **需要 root 权限或 sudo 访问**
- **需要网络连接用于安装依赖和 OpenClaw**

### 备份要求
- **备份文件必须包含完整的目录结构**
- **建议使用 `backup.sh local` 创建的完整备份**
- **MD5 校验确保备份完整性**

## 🛠️ 故障排除

### 常见问题

#### 1. 权限不足
```bash
# 解决方案：使用 sudo
sudo ./restore.sh backup.tar.gz
```

#### 2. 网络连接失败
```bash
# 解决方案：检查网络，重试
ping 8.8.8.8
```

#### 3. 备份文件损坏
```bash
# 解决方案：使用其他备份文件
md5sum backup.tar.gz
# 对比备份日志中的 MD5
```

#### 4. OpenClaw 安装失败
```bash
# 解决方案：手动安装 Node.js 和 OpenClaw
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs
npm install -g openclaw
```

## 📊 恢复能力验证

### 已验证的恢复内容
| 内容 | 状态 | 说明 |
|------|------|------|
| 人格特征文件 | ✅ | SOUL.md, USER.md, AGENTS.md, IDENTITY.md 等 |
| 记忆系统 | ✅ | memory/*.md + memory-db/ 向量数据库 |
| 自定义技能 | ✅ | ~/.agents/skills/ 目录 |
| 凭证目录 | ✅ | ~/.openclaw/credentials/ |
| 系统配置 | ✅ | systemd 服务 + crontab |
| 备份脚本 | ✅ | 完整的备份系统 |

### 灾难恢复场景
- **全新 Ubuntu 系统** → 完整恢复
- **系统崩溃重装** → 完整恢复  
- **迁移服务器** → 完整恢复
- **配置丢失** → 快速恢复

## 📞 支持

如果遇到问题，请查看：
- 恢复日志：`restore_YYYYMMDD_HHMMSS.log`
- OpenClaw 文档：https://docs.openclaw.ai
- 社区支持：https://discord.com/invite/clawd

---

**记住：定期备份是数据安全的第一道防线！**