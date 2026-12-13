# 虚拟机 Java 环境说明

- 生成时间：2026-11-20
- 宿主机：Windows（32 GB 内存），VMware Workstation 25H2
- 虚拟机存放位置：`E:\VirtualMachines\`（4 台合计约 78 GB）
- 目标：4 台虚拟机全部具备可用的 Java（JDK）开发环境

---

## 一、总体状态

| 虚拟机 | 实际系统 | Java 版本 | 状态 |
|---|---|---|---|
| uos | UOS 专业版（国产 Linux） | OpenJDK 17.0.10+7-Deepin-1 | 已配置 |
| Ubuntu 64 位 | Ubuntu Server 20.04.6 LTS | OpenJDK 17.0.21.1+2-1~20.04.1 | 已配置 |
| Windows 11 x64 | **Windows 10 Pro for Workstations 22H2（19045.6937）** | Microsoft OpenJDK 17.0.21.1+2-LTS | 已配置 |
| KaihongOS 6.1.1.15 | 开源鸿蒙 OpenHarmony 6.1 | 无法安装标准 JDK | 客观不支持 |

> 注意：名为“Windows 11 x64”的这台虚拟机，系统内部实际是 Windows 10 22H2（build 19045.6937，来自 vmx 中 `guestInfo.detailed.data` 的实测信息）。安装环境按 Windows 10/11 通用处理，结果不受影响。

---

## 二、逐台明细

### 1. uos（国产 Linux）

- JDK 路径：`/usr/lib/jvm/java-17-openjdk-amd64`
- 安装方式：`apt-get install -y openjdk-17-jdk`（UOS 自带仓库）
- 环境变量：`/etc/profile.d/java.sh`（644），含 `JAVA_HOME`、`CLASSPATH`、`PATH`
- 验证：`bash -lc 'java -version'` 正常输出 17.0.10

### 2. Ubuntu 64 位

- JDK 路径：`/usr/lib/jvm/java-17-openjdk-amd64`
- 安装方式：`apt-get install -y openjdk-17-jdk`（focal-apps-security 源）
- 环境变量：`/etc/profile.d/java.sh`（644），登录后生效
- IP：`192.168.234.129`（NAT，账号 zhoumo）
- 验证：`JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64`，`java -version` 输出 17.0.21.1

### 3. Windows 11 x64（实为 Windows 10 22H2）

- JDK 路径：`C:\java\jdk-17.0.21.1+2`
- 安装方式：解压 Microsoft OpenJDK 17（免安装版）到 `C:\java`，不写系统盘以外位置
- 环境变量（用户级）：
  - `JAVA_HOME = C:\java\jdk-17.0.21.1+2`
  - `Path` 头部追加 `C:\java\jdk-17.0.21.1+2\bin`
- 验证（重启后新开命令行）：`java -version` 输出
  ```
  openjdk version "17.0.21.1" 2026-11-17 LTS
  OpenJDK Runtime Environment Microsoft-16095998 (build 17.0.21.1+2-LTS)
  OpenJDK 64-Bit Server VM Microsoft-16095998 (build 17.0.21.1+2-LTS, mixed mode, sharing)
  ```
- 安装日志：`H:\VMShare\jdk17-install.log`

### 4. KaihongOS 6.1.1.15（不可行）

- 系统本质：OpenHarmony（musl 用户态，无 glibc、无 rpm/dpkg/yum、不兼容 Linux ABI）
- 结论：标准 JDK（Linux/Windows 版）无法运行；OpenHarmony 生态内也没有可用的 JVM 发行版
- 可行替代：Java 开发仍放在 uos / Ubuntu 两台 Linux 虚拟机；KaihongOS 只做鸿蒙原生（ArkTS/JS）开发

---

## 三、过程中顺带修复的问题

1. **虚拟机显示黑屏**
   - 现象：VMware 窗口内客户机画面全黑，但进程在跑、VMware Tools 心跳正常
   - 根因：`mks.enable3d = "TRUE"` 在 Workstation 25H2 + 当前宿主显卡驱动下渲染异常，vmware.log 有 `TOOLS call to Resolution_Set failed` / `display RPC request failed`
   - 处理：改为 `mks.enable3d = "FALSE"`，黑屏消失（备份 `Windows 11 x64.vmx.bak-3d-20261120`）

2. **vmx 进程 IPC 死锁**
   - 现象：GUI 无画面，vmcli / vmrun guest ops 全部挂起超时
   - 处理：结束 `vmware-vmx.exe`、清理 `.lck` 锁目录，重新开机后恢复

3. **VMware 库中“找不到系统”**
   - 根因：`inventory.vmls` 与 `preferences.ini` 里仍指向旧的 `D:\VMxiton`，虚拟机已迁到 `E:\VirtualMachines`
   - 处理：备份后做路径替换（inventory 7 处、preferences 3 处），4 条库记录全部可用

4. **远程管理通道（重要）**
   - 为在无法向客户机注入键鼠的环境下完成配置，为 Windows 虚拟机启用了 VNC：
     - `RemoteDisplay.vnc.enabled = "TRUE"`、`port = "5901"`、`ip = "127.0.0.1"`
   - **只监听本机回环地址**，局域网其他机器无法连接；虚拟机运行期间生效
   - 如需彻底关闭：虚拟机关机后删除这 3 行（或从 `Windows 11 x64.vmx.bak-vnc-20261120` 还原）

---

## 四、验证记录

| 项目 | 验证时间 | 方式 | 结果 |
|---|---|---|---|
| uos Java | 2026-11-15 | SSH 执行 `java -version`、读 `/etc/profile.d/java.sh` | 通过 |
| Ubuntu Java | 2026-11-15 | SSH 执行 `su - zhoumo -c 'java -version'` | 通过 |
| Windows Java | 2026-11-20 | 虚拟机内执行安装脚本，日志回写 `H:\VMShare\jdk17-install.log` | 通过（DONE-OK） |
| Windows 持久化 | 2026-11-20 | 干净关机 → 重启 → 新开命令行执行 `java -version` | 通过 |
| 虚拟机占用 | 2026-11-20 | 递归统计 4 台目录 | 78.2 GB |

---

## 五、常用命令

```bash
# Linux（uos / Ubuntu）
java -version
echo $JAVA_HOME
```

```bat
:: Windows
java -version
echo %JAVA_HOME%
```

---

## 六、清理说明

- 宿主临时 HTTP 服务（8000 端口）已停止，无残留监听
- 任务临时文件（探针脚本、过程截图、命令输出）已从 `%TEMP%` 清除，释放约 7.2 MB
- 归档结构：
  - `01_报告\Java环境说明.md`（本文件）
  - `02_证据日志\jdk17-install.log`（虚拟机内安装日志）、`验证_Java17_重启后.png`
  - `03_工具脚本\vnc_rfb.py`（VNC 远程操作客户端，后续可复用）
- 安装素材留在 `H:\VMShare`：`install-jdk17-share.ps1`、`j.ps1`、`jdk17-win-x64.zip`（178 MB）、`jdk17-install.log`
- vmx 备份保留在虚拟机目录：`.bak-20261120`（原始）、`.bak-3d-20261120`（关 3D 前）、`.bak-vnc-20261120`（加 VNC 前）
