// macOS 自动校时脚本（Hammerspoon 2，中国科学院国家授时中心 ntp.ntsc.ac.cn）
// 触发条件：
// 1. 每 10 分钟自动静默执行一次；
// 2. 系统解锁（screensDidUnlock）时自动静默执行一次；
// 3. 支持手动调用 globalThis.syncTimeNtsc() 或 hammerspoon2://sync-time-ntsc。
//
// 权限说明：
// 使用 sudo -n 免密执行 /usr/bin/sntp -sS ntp.ntsc.ac.cn。
// 首次使用前请在项目根目录执行一次：sudo bash scripts/setup-sudoers.sh

const CONFIG = {
  ntpServer: "ntp.ntsc.ac.cn",
  intervalSeconds: 10 * 60,
  retryDelaySeconds: 5,
  maxRetries: 6,
}

const STATE_KEY = "__macSyncTimeNtscState"
if (globalThis[STATE_KEY]) {
  const prev = globalThis[STATE_KEY]
  if (prev.timer) prev.timer.stop()
  if (prev.retryTimer) prev.retryTimer.stop()
  if (prev.unlockHandler) {
    hs.power.off("screensDidUnlock", prev.unlockHandler)
  }
}

const state = (globalThis[STATE_KEY] = {
  running: false,
  timer: null,
  retryTimer: null,
  unlockHandler: null,
  activeTasks: new Set(),
  lastRunAt: null,
  lastSuccessAt: null,
  lastResult: "idle",
  lastOutput: "",
})

function showAlert(msg, duration = 2) {
  hs.ui.alert(String(msg)).duration(duration).show()
}

function runTask(cmd, args, onDone) {
  let stdout = ""
  let stderr = ""
  let task = null

  task = hs.task.create(
    cmd,
    args || [],
    (exitCode, exitReason) => {
      state.activeTasks.delete(task)
      if (typeof onDone === "function") {
        onDone(exitCode, stdout, stderr, exitReason)
      }
    },
    hs.appinfo.environment || {},
    (stream, data) => {
      if (stream === "stdout") stdout += data
      else if (stream === "stderr") stderr += data
    }
  )

  if (!task) {
    if (typeof onDone === "function") onDone(-1, "", "task create failed", "failed")
    return null
  }

  state.activeTasks.add(task)
  task.start()
  return task
}

function formatOffsetSummary(lastLine) {
  const m = lastLine.match(/([+-]?\d+(?:\.\d+)?)\s+\+\/-\s+(\d+(?:\.\d+)?)/)
  if (!m) return ""
  const offsetSec = Number(m[1])
  const errSec = Number(m[2])
  const fmt = (sec) => {
    const abs = Math.abs(sec)
    if (abs < 1) return `${Math.round(abs * 1000)}ms`
    return `${abs.toFixed(3)}s`
  }
  const sign = offsetSec >= 0 ? "+" : "-"
  return `误差 ${sign}${fmt(offsetSec)}（±${fmt(errSec)}）`
}

function syncTimeNtsc(opts = {}) {
  const silent = opts.silent !== false
  if (state.running) {
    if (!silent) showAlert("正在校时中，请稍候")
    return "busy"
  }

  state.running = true
  state.lastRunAt = new Date().toISOString()

  if (state.retryTimer) {
    state.retryTimer.stop()
    state.retryTimer = null
  }

  function attempt(tryNum) {
    runTask(
      "/usr/bin/sudo",
      ["-n", "/usr/bin/sntp", "-sS", CONFIG.ntpServer],
      (exitCode, stdout, stderr) => {
        const out = (stdout || "").trim()
        const err = (stderr || "").trim()
        const combined = [out, err].filter(Boolean).join("\n")
        state.lastOutput = combined

        if (err.includes("a password is required") || err.includes("no tty present")) {
          state.running = false
          state.lastResult = "need_sudoers"
          if (!silent) {
            showAlert("校时失败：请先运行 sudo bash scripts/setup-sudoers.sh", 5)
          }
          return
        }

        const lines = out ? out.split(/\r?\n/) : []
        const lastLine = lines.length > 0 ? lines[lines.length - 1] : ""
        const ok = exitCode === 0 && lastLine.includes(CONFIG.ntpServer)

        if (ok) {
          state.running = false
          state.lastSuccessAt = new Date().toISOString()
          state.lastResult = "ok"
          if (!silent) {
            const summary = formatOffsetSummary(lastLine)
            showAlert(summary ? `校时成功：${summary}` : `校时成功（${CONFIG.ntpServer}）`)
          }
          return
        }

        if (tryNum < CONFIG.maxRetries) {
          state.lastResult = `retrying_${tryNum}`
          state.retryTimer = hs.timer.doAfter(CONFIG.retryDelaySeconds, () => {
            state.retryTimer = null
            attempt(tryNum + 1)
          })
        } else {
          state.running = false
          state.lastResult = "failed"
          if (!silent) {
            showAlert(`校时失败：${err || out || "未知错误"}`, 4)
          }
        }
      }
    )
  }

  attempt(1)
  return "started"
}

state.timer = hs.timer.doEvery(CONFIG.intervalSeconds, () => {
  syncTimeNtsc({ silent: true })
})

state.unlockHandler = () => {
  syncTimeNtsc({ silent: true })
}
hs.power.on("screensDidUnlock", state.unlockHandler)

hs.urlevent.bind("sync-time-ntsc", () => {
  syncTimeNtsc({ silent: false })
})

globalThis.syncTimeNtsc = (silent = false) => syncTimeNtsc({ silent })
globalThis.syncTimeNtscStatus = () => ({
  running: state.running,
  lastRunAt: state.lastRunAt,
  lastSuccessAt: state.lastSuccessAt,
  lastResult: state.lastResult,
  lastOutput: state.lastOutput,
})
