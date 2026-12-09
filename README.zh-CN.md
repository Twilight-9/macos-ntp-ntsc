# macos-ntp-ntsc

[English](README.md) | 简体中文

基于中国科学院国家授时中心（`ntp.ntsc.ac.cn`）的 macOS 轻量级自动校时工具，零第三方依赖，提供 **macOS 原生 `launchd` 后台定时**、**命令行手动校时** 与 **Hammerspoon 2（含屏幕解锁触发）** 三种使用方式。

## 特性

- **权威授时源**：默认使用中国科学院国家授时中心 `ntp.ntsc.ac.cn`，同步北京时间（CST）。
- **零外部依赖**：基于 macOS 内置 `/usr/bin/sntp`、`launchd` 与系统工具实现，无需安装 `ntp`/`chrony` 等第三方包。
- **失败自动重试**：网络尚未就绪或短暂超时时自动重试，避免唤醒瞬时失败。
- **最小权限控制**：`sudoers` 方案仅放行 `/usr/bin/sntp -sS ntp.ntsc.ac.cn` 单条命令，并通过 `visudo` 校验。

## 目录结构

```text
macos-ntp-ntsc/
├── launchd/
│   └── install.sh           # macOS 原生 LaunchDaemon 一键安装/卸载/状态查询
├── scripts/
│   ├── sync-time.sh         # 命令行校时脚本（支持重试与误差输出）
│   └── setup-sudoers.sh     # 最小权限 sudoers 免密配置/卸载脚本
├── hammerspoon2/
│   └── sync-time-ntsc.js    # Hammerspoon 2 独立脚本（定时 + 解锁自动校时）
├── LICENSE
├── README.md
└── README.zh-CN.md
```

## 快速开始

```bash
git clone https://github.com/Twilight-9/macos-ntp-ntsc.git
cd macos-ntp-ntsc
```

### 方式一：macOS 原生 `launchd` 自动校时（推荐）

无需任何第三方软件，也不需要配置 `sudoers`。系统启动后以 `LaunchDaemon` 在后台定期校准时间（默认每 600 秒 / 10 分钟一次）。

```bash
# 安装并启动（默认每 600 秒校时一次）
sudo bash launchd/install.sh

# 也可自定义校时间隔（单位：秒，例如每 1800 秒）
sudo bash launchd/install.sh 1800

# 查看服务状态与最近日志
bash launchd/install.sh status
```

### 方式二：命令行手动校时

直接运行 `scripts/sync-time.sh`（首次非 root 执行需输入密码，或先配置最小权限免密）：

```bash
# 配置最小权限 sudoers 免密（仅放行 /usr/bin/sntp -sS ntp.ntsc.ac.cn）
sudo bash scripts/setup-sudoers.sh

# 立即校时并打印与 CST 的误差（例如：校时成功：原比 CST 慢 12ms（+12ms，±3ms））
bash scripts/sync-time.sh

# 静默模式 / 指定参数
bash scripts/sync-time.sh --silent --retries 3
bash scripts/sync-time.sh --help
```

### 方式三：Hammerspoon 2（定时 + 解锁自动校时）

如果你已经使用 [Hammerspoon 2](https://www.hammerspoon.org/)，并希望在**屏幕解锁瞬间**也自动触发校时：

1. 先配置最小权限免密规则：

   ```bash
   sudo bash scripts/setup-sudoers.sh
   ```

2. 将 `hammerspoon2/sync-time-ntsc.js` 复制到你的 Hammerspoon 2 配置目录中并 `require` 引入，然后重载 Hammerspoon 2。
3. 支持三种触发方式：
   - 每 10 分钟自动静默校时
   - 屏幕解锁（`screensDidUnlock`）时自动静默校时
   - 手动调用 `globalThis.syncTimeNtsc()` 或 URL Scheme `open -g "hammerspoon2://sync-time-ntsc"`（带弹窗反馈误差）

## 卸载

```bash
# 卸载 launchd 定时任务及安装目录
sudo bash launchd/install.sh uninstall

# 如配置过 sudoers 免密规则，一并移除
sudo bash scripts/setup-sudoers.sh uninstall
```

## 安全说明

- `launchd/install.sh` 将脚本安装到 `/usr/local/libexec/macos-ntp-ntsc/sync-time.sh`（`root:wheel`，`755`）并创建 `/Library/LaunchDaemons/com.macos-ntp-ntsc.sync.plist`。
- `scripts/setup-sudoers.sh` 仅写入 `/etc/sudoers.d/macos-ntp-ntsc`，且仅对当前登录用户放行 `/usr/bin/sntp -sS ntp.ntsc.ac.cn`，执行前会经过 `/usr/sbin/visudo -cf` 校验。

## License

[MIT](LICENSE)
