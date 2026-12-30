<div align="center">
  <h1>KeyboardLock</h1>
  <p><b>擦鍵盤時鎖住 Mac 鍵盤，按一下鎖定，再按一下解鎖</b></p>
  <p><a href="README.md">English</a> · 繁體</p>
  <a href="https://github.com/sz9751210/KeyboardLock/stargazers"><img src="https://img.shields.io/github/stars/sz9751210/KeyboardLock?style=flat-square" alt="Stars"></a>
  <a href="https://github.com/sz9751210/KeyboardLock/releases"><img src="https://img.shields.io/github/v/release/sz9751210/KeyboardLock?label=version&style=flat-square" alt="Version"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL_v3-blue.svg?style=flat-square" alt="License"></a>
  <a href="https://github.com/sz9751210/KeyboardLock/commits"><img src="https://img.shields.io/github/commit-activity/m/sz9751210/KeyboardLock?style=flat-square" alt="Commits"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-blue?style=flat-square" alt="macOS 13+">
</div>

<p align="center">
  <img src="./docs/img/ready.png" alt="KeyboardLock 待鎖定畫面" width="360" />
  <img src="./docs/img/locked.png" alt="KeyboardLock 鎖定中畫面" width="360" />
</p>

## 功能

- **一鍵鎖定**：擋下一般按鍵、修飾鍵，以及音量、亮度等媒體鍵
- **滑鼠解鎖**：滑鼠與觸控板照常使用，鎖定時視窗保持在最上層
- **自動解鎖**：30 秒、1、2 或 5 分鐘後自動恢復鍵盤
- **檢查更新**：在 App 選單按「檢查更新」，有新版就能前往下載頁
- **輕巧原生**：只用 Swift 與 AppKit，沒有相依套件或背景服務

## 快速開始

KeyboardLock 支援 macOS 13 及更高版本，相容 Intel 與 Apple Silicon 晶片。

**下載安裝**

1. 從[最新版本](https://github.com/sz9751210/KeyboardLock/releases/latest)下載 zip，解壓縮後把 KeyboardLock 移到「應用程式」。
2. 開啟 App。因為沒有經過 Apple 公證，第一次會被 macOS 擋下。macOS 13 和 14 請按住 Control 點 App，選「打開」；macOS 15 以上請到「系統設定 → 隱私權與安全性」按「強制打開」。

**從原始碼編譯**

需要 Xcode Command Line Tools（`xcode-select --install`）。

```bash
git clone https://github.com/sz9751210/KeyboardLock.git
cd KeyboardLock
make install                 # 編譯並複製到「應用程式」
```

**授權**

1. 開啟 KeyboardLock，按「開啟授權」。
2. 到「系統設定 → 隱私權與安全性」允許 KeyboardLock，位置依 macOS 版本而不同：

| macOS | 面板 | 操作 |
|---|---|---|
| 13 到 26 | 「輔助使用」 | 打開 KeyboardLock |
| 27.0 到 27.2 | 「裝置控制和資料取用」（Device Control and Data Access） | 打開 KeyboardLock |
| 27.3 以上 | 「覆蓋系統與App防護」（System & App Protection Override） | 按「＋」加入 KeyboardLock，選「覆蓋系統防護」 |

macOS 27.3 以上的「輔助使用」只列出輔助工具，KeyboardLock 不會出現在那裡。

> ⚠️ 這個權限很大，macOS 會警告 App 能讀取你的資料並控制 Mac。目前沒有找到只允許攔截全系統按鍵的較小權限。KeyboardLock 如何使用它，請見[安全](#安全)；不擦鍵盤時也可以把權限移除。

**使用**

1. 選擇自動解鎖時間，按「鎖定鍵盤」。
2. 擦拭鍵盤。
3. 按「解鎖鍵盤」，或等倒數結束。

## 安全

KeyboardLock 會攔截按鍵，所以設計上以「一定能恢復鍵盤」為優先。

- Mac 睡眠、切換使用者或權限被關閉時，也會自動解鎖
- 結束 App 就會恢復鍵盤
- 按鍵只計算次數後丟棄，不會儲存，也不會傳送到任何地方
- 只有按下「檢查更新」時才會連網，向 GitHub 查詢最新版本號，不會自動下載或安裝

## 限制

- 電源鍵與 Touch ID 擋不住，擦拭時請避開
- 鎖定時 Caps Lock 可能仍會切換，KeyboardLock 會在解鎖時還原
- 其他 App 使用安全鍵盤輸入（例如密碼欄位）時，按鍵可能擋不住，KeyboardLock 會顯示警告
- App 沒有 Apple Developer ID 簽章，修改原始碼並重新編譯，或更新到新版後，可能要在權限清單移除 KeyboardLock 再重新加入

## 開發

```bash
make                         # 編譯 build/KeyboardLock.app
make test                    # 執行測試
make clean                   # 移除編譯產物
./scripts/release.sh         # 打包通用版 App 到 build/release
```

終端機有同樣的權限時，`make test` 會鎖住鍵盤幾秒；沒有權限時只測試事件過濾，其餘略過。

```text
Sources/      App 原始碼：KeyboardLocker（事件攔截）、CapsLock（大小寫狀態）、PermissionGuide（授權說明）、UpdateChecker（檢查更新）與 AppDelegate（視窗）
Tests/        測試程式
Resources/    Info.plist 與 App 圖示
scripts/      編譯、測試、發佈與圖示腳本
docs/img/     README 圖片
```

## 授權

KeyboardLock 基於 GPL-3.0 條款開源，詳見 [LICENSE](LICENSE)。散布修改後的版本時，需採用相同的授權條款。
