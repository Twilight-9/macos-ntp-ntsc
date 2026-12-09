# macos-ntp-ntsc

English | [简体中文](README.zh-CN.md)

A lightweight, zero-dependency macOS time synchronization tool using the National Time Service Center of China (`ntp.ntsc.ac.cn`). It provides **native `launchd` background scheduling**, a **CLI script**, and a **Hammerspoon 2 integration** (including screen-unlock auto sync).

## Features

- **Authoritative Time Source**: Syncs against `ntp.ntsc.ac.cn` (National Time Service Center, Chinese Academy of Sciences / CST).
- **Zero External Dependencies**: Uses built-in macOS `/usr/bin/sntp`, `launchd`, and system utilities—no third-party packages like `ntp` or `chrony` required.
- **Automatic Retries**: Automatically retries on transient network timeouts (e.g., right after wake from sleep).
- **Least-Privilege `sudoers`**: The optional passwordless setup whitelists only `/usr/bin/sntp -sS ntp.ntsc.ac.cn`, validated with `visudo`.

## Directory Structure

```text
macos-ntp-ntsc/
├── launchd/
│   └── install.sh           # Native macOS LaunchDaemon install / uninstall / status script
├── scripts/
│   ├── sync-time.sh         # CLI time-sync script with retries and offset reporting
│   └── setup-sudoers.sh     # Least-privilege sudoers setup / uninstall script
├── hammerspoon2/
│   └── sync-time-ntsc.js    # Standalone Hammerspoon 2 script (interval + unlock triggers)
├── LICENSE
├── README.md
└── README.zh-CN.md
```

## Quick Start

```bash
git clone https://github.com/Twilight-9/macos-ntp-ntsc.git
cd macos-ntp-ntsc
```

### Option 1: Native macOS `launchd` Auto Sync (Recommended)

Requires no third-party software and no `sudoers` configuration. Runs as a system `LaunchDaemon` in the background (default interval: every 600 seconds / 10 minutes).

```bash
# Install and start (defaults to syncing every 600 seconds)
sudo bash launchd/install.sh

# Or specify a custom interval in seconds (e.g., every 1800 seconds)
sudo bash launchd/install.sh 1800

# Check service status and recent logs
bash launchd/install.sh status
```

### Option 2: CLI Manual Sync

Run `scripts/sync-time.sh` directly (or configure least-privilege passwordless `sudo` first):

```bash
# Configure least-privilege passwordless sudo (only allows /usr/bin/sntp -sS ntp.ntsc.ac.cn)
sudo bash scripts/setup-sudoers.sh

# Sync immediately and print clock offset against CST
bash scripts/sync-time.sh

# Silent mode / custom options
bash scripts/sync-time.sh --silent --retries 3
bash scripts/sync-time.sh --help
```

### Option 3: Hammerspoon 2 (Interval + Screen-Unlock Auto Sync)

If you use [Hammerspoon 2](https://www.hammerspoon.org/) and also want automatic sync right when unlocking your Mac:

1. Configure the least-privilege `sudoers` rule first:

   ```bash
   sudo bash scripts/setup-sudoers.sh
   ```

2. Copy `hammerspoon2/sync-time-ntsc.js` into your Hammerspoon 2 config directory, `require` it, and reload Hammerspoon 2.
3. Supported triggers:
   - Silent sync every 10 minutes
   - Silent sync on screen unlock (`screensDidUnlock`)
   - Manual trigger via `globalThis.syncTimeNtsc()` or URL scheme `open -g "hammerspoon2://sync-time-ntsc"` (shows an alert with the offset)

## Uninstall

```bash
# Uninstall the launchd daemon and installed helper directory
sudo bash launchd/install.sh uninstall

# Remove the sudoers rule if you configured passwordless CLI/Hammerspoon access
sudo bash scripts/setup-sudoers.sh uninstall
```

## Security Notes

- `launchd/install.sh` installs the script to `/usr/local/libexec/macos-ntp-ntsc/sync-time.sh` (`root:wheel`, `755`) and creates `/Library/LaunchDaemons/com.macos-ntp-ntsc.sync.plist`.
- `scripts/setup-sudoers.sh` writes `/etc/sudoers.d/macos-ntp-ntsc`, allowing only the current login user to run `/usr/bin/sntp -sS ntp.ntsc.ac.cn` without a password, validated via `/usr/sbin/visudo -cf` before installation.

## License

[MIT](LICENSE)
