#!/bin/bash
# macOS 命令行校时脚本（默认使用中国科学院国家授时中心 ntp.ntsc.ac.cn）

set -u

SERVER="ntp.ntsc.ac.cn"
MAX_TRIES=5
RETRY_DELAY=1
SILENT=0

usage() {
  cat <<'EOF'
用法: sync-time.sh [选项]

选项:
  -q, --silent        静默模式（仅在错误时输出）
  -s, --server HOST   指定 NTP 服务器（默认: ntp.ntsc.ac.cn）
  -r, --retries N     最大重试次数（默认: 5）
  -h, --help          显示帮助信息
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    -q|--silent)
      SILENT=1
      shift
      ;;
    -s|--server)
      if [ $# -lt 2 ] || [ -z "${2:-}" ]; then
        echo "错误: --server 需要提供服务器地址" >&2
        exit 2
      fi
      SERVER="$2"
      shift 2
      ;;
    -r|--retries)
      if [ $# -lt 2 ] || ! [[ "${2:-}" =~ ^[1-9][0-9]*$ ]]; then
        echo "错误: --retries 需要正整数" >&2
        exit 2
      fi
      MAX_TRIES="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "未知选项: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

LINE=""

for ((i=1; i<=MAX_TRIES; i++)); do
  if [ "$(id -u)" -eq 0 ]; then
    OUT=$(/usr/bin/sntp -sS "$SERVER" 2>&1)
  else
    OUT=$(/usr/bin/sudo -n /usr/bin/sntp -sS "$SERVER" 2>&1)
  fi
  STATUS=$?

  if echo "$OUT" | grep -qE "a password is required|no tty present"; then
    echo "未配置免密：请先运行 sudo bash scripts/setup-sudoers.sh" >&2
    exit 1
  fi

  LINE=$(echo "$OUT" | grep "$SERVER" | tail -1)
  if [ "$STATUS" -eq 0 ] && [ -n "$LINE" ]; then
    break
  fi
  LINE=""
  [ "$i" -lt "$MAX_TRIES" ] && sleep "$RETRY_DELAY"
done

if [ -z "$LINE" ]; then
  echo "校时失败（重试 ${MAX_TRIES} 次均超时），请检查网络或 NTP 连通性" >&2
  exit 1
fi

if [ "$SILENT" -eq 1 ]; then
  exit 0
fi

if [ -x /usr/bin/python3 ]; then
  /usr/bin/python3 - "$LINE" "$SERVER" <<'PY'
import re
import sys

line = sys.argv[1]
server = sys.argv[2]
m = re.search(r'([+-]?\d+(?:\.\d+)?)\s+\+/-\s+(\d+(?:\.\d+)?)', line)
if not m:
    print(f"校时成功（{server}）")
    sys.exit(0)

offset = float(m.group(1))
err = float(m.group(2))

def fmt(v: float) -> str:
    a = abs(v)
    return f"{round(a * 1000)}ms" if a < 1 else f"{a:.3f}s"

direction = "慢" if offset > 0 else ("快" if offset < 0 else "同步")
sign = "+" if offset >= 0 else "-"
if direction == "同步":
    print(f"校时成功：与 CST 完全同步（±{fmt(err)}）")
else:
    print(f"校时成功：原比 CST {direction} {fmt(offset)}（{sign}{fmt(offset)}，±{fmt(err)}）")
PY
else
  echo "校时成功（${SERVER}）"
fi
