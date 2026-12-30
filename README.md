<div align="center">
  <h1>KeyboardLock</h1>
  <p><b>Lock your Mac keyboard while you clean it. One click to lock, one click to unlock.</b></p>
  <p>English · <a href="README_TW.md">繁體</a></p>
  <a href="https://github.com/sz9751210/KeyboardLock/stargazers"><img src="https://img.shields.io/github/stars/sz9751210/KeyboardLock?style=flat-square" alt="Stars"></a>
  <a href="https://github.com/sz9751210/KeyboardLock/releases"><img src="https://img.shields.io/github/v/release/sz9751210/KeyboardLock?label=version&style=flat-square" alt="Version"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL_v3-blue.svg?style=flat-square" alt="License"></a>
  <a href="https://github.com/sz9751210/KeyboardLock/commits"><img src="https://img.shields.io/github/commit-activity/m/sz9751210/KeyboardLock?style=flat-square" alt="Commits"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-blue?style=flat-square" alt="macOS 13+">
</div>

<p align="center">
  <img src="./docs/img/ready.png" alt="KeyboardLock ready to lock" width="360" />
  <img src="./docs/img/locked.png" alt="KeyboardLock with the keyboard locked" width="360" />
</p>

> 💡 The app interface is in Traditional Chinese only.

## Features

- **One-click lock**: Blocks regular keys, modifiers, and media keys such as volume and brightness
- **Mouse unlock**: The mouse and trackpad keep working, and the window stays on top while locked
- **Automatic unlock**: Restores the keyboard after 30 seconds, 1, 2, or 5 minutes
- **Update check**: Choose **檢查更新** (Check for updates) in the app menu to look for a new release and open the download page
- **Small and native**: Plain Swift and AppKit, with no dependencies or background service

## Quick Start

KeyboardLock requires macOS 13 or newer and supports both Intel and Apple Silicon Macs.

**Download**

1. Get the zip from the [latest release](https://github.com/sz9751210/KeyboardLock/releases/latest), unzip it, and move KeyboardLock to Applications.
2. Open it. macOS blocks it the first time because the app is not notarized by Apple. On macOS 13 and 14, Control-click the app and choose **Open**. On macOS 15 or newer, go to **System Settings > Privacy & Security** and click **Open Anyway**.

**Or build from source**

This needs the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/sz9751210/KeyboardLock.git
cd KeyboardLock
make install                 # Build and copy to /Applications
```

**Grant access**

1. Open KeyboardLock and click **開啟授權** (Grant access).
2. In **System Settings > Privacy & Security**, allow KeyboardLock. The place depends on your macOS version:

| macOS | Pane | What to do |
|---|---|---|
| 13 to 26 | **Accessibility** | Turn on KeyboardLock |
| 27.0 to 27.2 | **Device Control and Data Access** | Turn on KeyboardLock |
| 27.3 or newer | **System & App Protection Override** | Click **+**, add KeyboardLock, and choose **Override System Protections** |

On macOS 27.3 or newer, the **Accessibility** pane lists only assistive apps, so KeyboardLock does not appear there.

> ⚠️ This permission is broad. macOS warns that the app can read your data and control your Mac, and we know of no narrower one that lets an app block keys system-wide. See [Safety](#safety) for what KeyboardLock does with it. You can remove the permission whenever you are not cleaning.

**Use**

1. Choose the automatic unlock time, then click **鎖定鍵盤** (Lock keyboard).
2. Clean the keyboard.
3. Click **解鎖鍵盤** (Unlock keyboard), or wait for the countdown.

## Safety

KeyboardLock intercepts key presses, so it is built to give the keyboard back.

- It also unlocks when the Mac sleeps, you switch users, or the permission is revoked
- Quitting the app always restores the keyboard
- Key presses are counted and dropped; they are never stored or sent anywhere
- The app goes online only when you check for updates, to ask GitHub for the latest version number. It never downloads or installs anything

## Limitations

- The power button and Touch ID cannot be blocked, so avoid them while cleaning
- Caps Lock may still toggle while locked; KeyboardLock restores it when you unlock
- Keys may get through while another app uses secure keyboard entry, such as a password field. KeyboardLock shows a warning when this happens
- The app is not signed with an Apple Developer ID. After you rebuild from changed source or update to a new version, you may need to remove KeyboardLock from the permission list and add it again

## Development

```bash
make                         # Build build/KeyboardLock.app
make test                    # Run tests
make clean                   # Remove build output
./scripts/release.sh         # Package a universal app into build/release
```

`make test` locks the keyboard for a few seconds if your terminal has the same permission. Otherwise it tests only the event filter and skips the rest.

```text
Sources/      App source: KeyboardLocker (event tap), CapsLock, PermissionGuide, UpdateChecker, and AppDelegate (window)
Tests/        Test program
Resources/    Info.plist and app icon
scripts/      Build, test, release, and icon scripts
docs/img/     README images
```

## License

KeyboardLock is open source under GPL-3.0; see [LICENSE](LICENSE). Modified versions you distribute must stay under the same license.
