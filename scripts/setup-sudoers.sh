#!/bin/bash
# 一次性安装：为国家授时中心校时命令添加最小权限 sudoers 免密白名单
# 用法:
#   sudo bash scripts/setup-sudoers.sh
#   sudo bash scripts/setup-sudoers.sh uninstall

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "请使用 sudo 运行此脚本" >&2
  exit 1
fi

SUDOERS="/etc/sudoers.d/macos-ntp-ntsc"

if [ "${1:-}" = "uninstall" ]; then
  rm -f "$SUDOERS"
  echo "已卸载免密规则：$SUDOERS"
  exit 0
fi

USER_NAME="${SUDO_USER:-$(logname 2>/dev/null || true)}"
if [ -z "$USER_NAME" ] || [ "$USER_NAME" = "root" ]; then
  echo "无法识别普通用户名，请以普通用户身份通过 sudo 运行此脚本" >&2
  exit 1
fi

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

cat > "$TMP" <<EOT
$USER_NAME ALL=(root) NOPASSWD: /usr/bin/sntp -sS ntp.ntsc.ac.cn
EOT

/usr/sbin/visudo -cf "$TMP" >/dev/null
/usr/bin/install -m 440 -o root -g wheel "$TMP" "$SUDOERS"
echo "已安装免密规则：$SUDOERS（仅允许 $USER_NAME 免密执行 /usr/bin/sntp -sS ntp.ntsc.ac.cn）"
