# 安全漏洞详细列表

## 高风险 🔴

### 1. 硬编码数据库凭证
- **位置**：`carbon-admin/src/main/resources/application-druid.yml` 第 10-11 行
- **问题**：数据库用户名 `zhoumo` 和密码 `123qwe...` 硬编码
- **影响**：
  - 被 git 追踪，永久保存在仓库历史中
  - 知道项目位置的人可直接访问数据库
  - 本地开发、CI/CD、生产环境混淆
- **修复**：
  ```yaml
  # ❌ 错误方式
  username: zhoumo
  password: 123qwe...
  
  # ✅ 正确方式
  username: ${SPRING_DATASOURCE_USERNAME:root}
  password: ${SPRING_DATASOURCE_PASSWORD}
  ```

### 2. Druid 管理控制台默认凭证
- **位置**：`carbon-admin/src/main/resources/application-druid.yml` 第 50-51 行
- **问题**：Druid 控制台默认用户 `ruoyi`、密码 `123456`
- **影响**：
  - Druid 通常暴露在 `/druid/*` 路径
  - 任何人可用默认密码登录数据库监控面板
  - 可看到所有 SQL 执行、连接池状态等敏感信息
- **修复**：关闭生产环境的 Druid web 界面，或使用强密码

### 3. JWT Secret 过于简单
- **位置**：`carbon-admin/src/main/resources/application.yml` 第 98 行
- **问题**：`secret: abcdefghijklmnopqrstuvwxyz`（字母表顺序）
- **影响**：
  - JWT token 可被轻易伪造
  - token 有效期 600s（可考虑根据场景调整）
- **修复**：
  ```bash
  # 生成强随机 secret
  openssl rand -base64 32
  # 结果示例：9f4c8e2d7a1b6f4c8e2d7a1b6f4c8e2d7a1b6f4c8e2d7a1b6f4c8e2d7a1b6f
  ```

---

## 中风险 🟡

### 4. demo 模式启用
- **位置**：`carbon-admin/src/main/resources/application.yml` 第 10 行
- **问题**：`demoEnabled: true` 在教学环境中常见，但生产环境不应启用
- **影响**：某些数据删除可能被拦截或仅标记为逻辑删除
- **修复**：
  ```yaml
  zhonghui:
    demoEnabled: ${DEMO_MODE:false}  # 生产默认关闭
  ```

### 5. 日志级别设为 DEBUG
- **位置**：`carbon-admin/src/main/resources/application.yml` 第 39 行
- **问题**：`com.zhonghui: debug` 在生产环境会输出过多日志
- **影响**：
  - 性能下降
  - 敏感信息可能被记录到日志
  - 日志文件快速增长导致磁盘爆满
- **修复**：
  ```yaml
  logging:
    level:
      com.zhonghui: ${LOG_LEVEL:info}  # 生产默认 info
  ```

### 6. Redis 连接无密码（可能）
- **位置**：`carbon-admin/src/main/resources/application.yml` 第 79 行
- **问题**：`password:` 为空（如果 Redis 启用了密码，需要配置）
- **影响**：本地开发可能无密码，但生产环境应启用 Redis 密码
- **修复**：
  ```yaml
  spring:
    redis:
      password: ${REDIS_PASSWORD}  # 从环境变量读取
  ```

---

## 低风险 🟡（建议改进）

### 7. 文件上传路径硬编码
- **位置**：`carbon-admin/src/main/resources/application.yml` 第 12 行
- **问题**：`profile: C:/carbon/uploadPath`（Windows 路径）
- **影响**：
  - 跨平台开发时出错
  - 生产环境需要手动修改
- **修复**：
  ```yaml
  zhonghui:
    profile: ${UPLOAD_PATH:/data/carbon/uploadPath}
  ```

---

## 教学环境特殊说明

这是一个**教学项目**，以上安全问题的严重性需要分层理解：

| 环境 | 建议 |
|------|------|
| **本地学习** | 可接受（本地 MySQL 无外网暴露） |
| **学校练习环境** | 应改为使用环境变量 |
| **生产/演示环境** | 必须修复所有高风险项 |
| **教学材料** | 应在 README 中标注安全提示 |

---

## 快速修复步骤

### 步骤 1：创建环境配置文件
```bash
# 创建 application-prod.yml（不入库）
# 创建 .env.example（入库，作为示例模板）
```

### 步骤 2：修改配置使用环境变量
```yaml
# application.yml
spring:
  datasource:
    druid:
      master:
        username: ${DB_USER}
        password: ${DB_PASSWORD}

token:
  secret: ${JWT_SECRET}
```

### 步骤 3：更新 .gitignore
```
application-prod.yml
application-local.yml
.env
.env.local
```

### 步骤 4：在启动脚本中设置环境变量
```bash
#!/bin/bash
export DB_USER=your_db_user
export DB_PASSWORD=your_db_password
export JWT_SECRET=$(openssl rand -base64 32)
export LOG_LEVEL=info

java -jar carbon-admin.jar --spring.profiles.active=prod
```

---

**风险等级汇总**：
- 🔴 高风险：3 个（需立即修复）
- 🟡 中风险：3 个（生产环境需修复）
- 🟡 低风险：1 个（建议改进）

**审查官**：代码质量对抗官
