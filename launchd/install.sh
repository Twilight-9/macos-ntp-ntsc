#!/bin/bash
# macOS 原生 LaunchDaemon 定时自动校时安装/卸载/状态管理脚本
# 用法:
#   sudo bash launchd/install.sh [interval_seconds]   # 安装并启动（默认每 600 秒）
#   sudo bash launchd/install.sh uninstall            # 卸载并清理
#   bash launchd/install.sh status                    # 查看运行状态与最近日志

set -euo pipefail

LABEL="com.macos-ntp-ntsc.sync"
PLIST="/Library/LaunchDaemons/${LABEL}.plist"
LIBEXEC_DIR="/usr/local/libexec/macos-ntp-ntsc"
TARGET_SCRIPT="${LIBEXEC_DIR}/sync-time.sh"
LOG_FILE="/var/log/macos-ntp-ntsc.log"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SOURCE_SCRIPT="$(cd "${SCRIPT_DIR}/.." && pwd)/scripts/sync-time.sh"

require_root() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "请使用 sudo 运行此操作" >&2
    exit 1
  fi
}

cmd="${1:-install}"

case "$cmd" in
  status)
    if /bin/launchctl print "system/${LABEL}" >/dev/null 2>&1; then
      echo "服务已加载：system/${LABEL}"
      /bin/launchctl print "system/${LABEL}" | grep -E "state =|last exit code =|runs =" || true
    else
      echo "服务未安装或未加载：${LABEL}"
    fi
    if [ -f "$LOG_FILE" ]; then
      echo "--- 最近日志 ($LOG_FILE) ---"
      tail -n 10 "$LOG_FILE" 2>/dev/null || true
    fi
    exit 0
    ;;
  uninstall)
    require_root
    /bin/launchctl bootout system "$PLIST" 2>/dev/null || true
    rm -f "$PLIST"
    rm -rf "$LIBEXEC_DIR"
    echo "已卸载 LaunchDaemon：${LABEL}"
    exit 0
    ;;
  install)
    INTERVAL="${2:-600}"
    ;;
  *)
    if [[ "$cmd" =~ ^[1-9][0-9]*$ ]]; then
      INTERVAL="$cmd"
    else
      echo "用法: $0 [install [秒数]|uninstall|status]" >&2
      exit 2
    fi
    ;;
esac

require_root

if ! [[ "$INTERVAL" =~ ^[1-9][0-9]*$ ]]; then
  echo "错误: 校时间隔必须为正整数（秒）" >&2
  exit 2
fi

if [ ! -f "$SOURCE_SCRIPT" ]; then
  echo "错误: 未找到源脚本 $SOURCE_SCRIPT" >&2
  exit 1
fi

/usr/bin/install -d -m 755 -o root -g wheel "$LIBEXEC_DIR"
/usr/bin/install -m 755 -o root -g wheel "$SOURCE_SCRIPT" "$TARGET_SCRIPT"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${TARGET_SCRIPT}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>StartInterval</key>
  <integer>${INTERVAL}</integer>
  <key>StandardOutPath</key>
  <string>${LOG_FILE}</string>
  <key>StandardErrorPath</key>
  <string>${LOG_FILE}</string>
</dict>
</plist>
EOF

chown root:wheel "$PLIST"
chmod 644 "$PLIST"

/bin/launchctl bootout system "$PLIST" 2>/dev/null || true
/bin/launchctl bootstrap system "$PLIST"

echo "已安装并启动 LaunchDaemon：${LABEL}（间隔 ${INTERVAL}s，日志：$LOG_FILE）"
