<p align="center">
  <img src="assets/app_icon.png" width="128" height="128" alt="AI Rate Limits Icon" />
</p>

<h1 align="center">AI Rate Limits</h1>

<p align="center">
  Native macOS Menu Bar app & <strong>WidgetKit</strong> desktop widget for tracking <strong>Codex</strong>, <strong>Claude Code</strong>, and <strong>Antigravity</strong> rate limits in one place.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2014%2B-black?logo=apple" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white" alt="Swift 5.9" />
  <img src="https://img.shields.io/badge/WidgetKit-Native-007AFF?logo=apple" alt="Native WidgetKit" />
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License" />
</p>

<p align="center">
  <img src="assets/hero_banner.jpg" alt="AI Rate Limits macOS WidgetKit & Menu Bar Preview" width="100%" />
</p>

---

## Features

- **Native macOS WidgetKit Extension** — Add directly from the macOS **Edit Widgets** gallery onto your **Desktop** or **Notification Center**:
  - **Small:** Compact overview of all three providers (`Codex`, `Claude`, `Antigravity`) with progress bars and primary percentages.
  - **Medium:** Three-column card displaying `5h` and `Weekly` windows plus reset countdowns (`↺ 3h 10m`).
  - **Large:** Full dashboard showing every quota bucket, including **Gemini** and **Claude/GPT** groups in Antigravity.
- **Lightweight Menu Bar Companion (`LSUIElement`)** — Stays out of your Dock and displays live percentages (`CDX · CLD · AGY`) right in the menu bar.
- **Remaining / Used Toggle** — Switch instantly between remaining quota and used percentage.
- **Smart Auto-Refresh & Reset Countdowns** — Updates automatically (configurable 2–10 min) and pushes fresh snapshots to the WidgetKit extension via a shared **App Group** container.
- **Privacy-First & Zero Manual API Keys** — Reuses the CLIs and local credentials you are already signed into on your Mac.

## Supported Providers

| Provider | How quota is fetched | Windows shown |
| :--- | :--- | :--- |
| **Codex** (`CDX`) | Live Codex OAuth API (`~/.codex/auth.json`) with automatic fallback to local session logs (`~/.codex/sessions/**/rollout-*.jsonl`) | `5h Window`, `Weekly` |
| **Claude Code** (`CLD`) | Anthropic OAuth usage endpoint using macOS Keychain (`Claude Code-credentials`) or `~/.claude/.credentials.json` (with `429` backoff, caching & automatic `proxyguard` HTTP proxy detection) | `5h Window`, `Weekly (All)`, `Weekly (Sonnet)`, `Weekly (Opus)` |
| **Antigravity** (`AGY`) | Official `agy usage --json` CLI command (`~/.gemini/bin/agy`) | `Gemini · 5h`, `Gemini · Weekly`, `Claude/GPT · 5h`, `Claude/GPT · Weekly` |

---

## Installation

### Option 1: Prebuilt DMG (Recommended)

1. Download **`AI-Rate-Limits-1.0.0.dmg`** from the [Releases](../../releases) page.
2. Open the `.dmg` and drag **`RateLimitWidget.app`** into **`Applications`**.
3. Launch **`RateLimitWidget`** from Applications (it appears in the macOS menu bar).
4. If macOS prompts to allow access to Keychain for `Claude Code-credentials`, click **Always Allow**.

### Option 2: Add the Native macOS Widget

1. Right-click an empty spot on your **Desktop** (or open **Notification Center**) and choose **Edit Widgets...**.
2. Search for **`AI Rate Limits`**.
3. Drag the **Small**, **Medium**, or **Large** widget onto your Desktop or Notification Center.

### Option 3: Build from Source

Requirements:
- macOS 14.0+ (Sonoma or newer)
- Xcode 15+ (tested on Xcode 27.2)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

```bash
git clone https://github.com/DrPourya/ai-rate-limits-widget.git
cd ai-rate-limits-widget

# 1. Update DEVELOPMENT_TEAM in project.yml and appGroupID in:
#    - Sources/Shared/SharedQuotaStore.swift
#    - Config/RateLimitWidget.entitlements
#    - Config/RateLimitWidgetExtension.entitlements

# 2. Generate Xcode project
xcodegen generate

# 3. Build Release app + WidgetKit extension
xcodebuild -project RateLimitWidget.xcodeproj \
  -scheme RateLimitWidget \
  -configuration Release \
  build
```

---

## Architecture

```
RateLimitWidget/
├── Config/
│   ├── App-Info.plist
│   ├── Widget-Info.plist
│   ├── RateLimitWidget.entitlements
│   └── RateLimitWidgetExtension.entitlements
├── Sources/
│   ├── Shared/
│   │   └── SharedQuotaStore.swift        # App Group JSON bridge (app -> WidgetKit)
│   ├── RateLimitWidget/
│   │   ├── AppDelegate.swift
│   │   ├── Models.swift
│   │   ├── Assets.xcassets/AppIcon.appiconset/
│   │   ├── Services/
│   │   │   ├── CodexProvider.swift
│   │   │   ├── ClaudeProvider.swift
│   │   │   ├── AntigravityProvider.swift
│   │   │   └── QuotaManager.swift
│   │   └── UI/
│   │       ├── DesignSystem.swift
│   │       ├── MenuBarView.swift
│   │       ├── DesktopWidgetView.swift
│   │       └── DesktopWidgetController.swift
│   └── WidgetExtension/
│       └── RateLimitWidgetBundle.swift   # Native macOS WidgetKit extension
├── assets/
│   ├── app_icon.png
│   └── hero_banner.jpg
├── project.yml
└── LICENSE
```

> **Why an App + WidgetKit Extension?**  
> macOS WidgetKit extensions run inside a strict App Sandbox and cannot spawn external CLI binaries (like `agy`) or read arbitrary home-directory session logs. The lightweight menu bar app fetches fresh data and writes a single JSON snapshot into the shared App Group container, then calls `WidgetCenter.shared.reloadAllTimelines()` so your native widgets update immediately.

---

## Troubleshooting

- **Widget not visible in Edit Widgets right after install:**  
  Run these commands in Terminal and reopen Edit Widgets:
  ```bash
  /System/Library/Frameworks/CoreServices.framework/Versions/Current/Frameworks/LaunchServices.framework/Versions/Current/Support/lsregister -f -R /Applications/RateLimitWidget.app
  pluginkit -a /Applications/RateLimitWidget.app/Contents/PlugIns/RateLimitWidgetExtension.appex
  ```
- **Claude shows expired token (`401`):**  
  Run `claude` once in Terminal to refresh your OAuth token, then click **Refresh** in the menu bar popover.
- **Gatekeeper warning when opening a downloaded DMG:**  
  Right-click `RateLimitWidget.app` → **Open**, or run `xattr -cr /Applications/RateLimitWidget.app`.

---

## راهنمای فارسی

اپ **AI Rate Limits** یک ابزار سبک نیتیو مک (منوبار + ویجت رسمی **WidgetKit**) است که میزان ریت‌لیمیت و سهمیهٔ **Codex**، **Claude Code** و **Antigravity** را یکجا روی دسکتاپ، مرکز اعلان (Notification Center) و نوار منوی مک نمایش می‌دهد.

### نصب و استفاده
1. فایل نصبی **`AI-Rate-Limits-1.0.0.dmg`** را از بخش **Releases** دانلود کنید.
2. اپلیکیشن **`RateLimitWidget.app`** را داخل پوشهٔ **Applications** بکشید و یک‌بار اجرا کنید.
3. روی دسکتاپ کلیک راست کنید → **Edit Widgets...** → عبارت **AI Rate Limits** را جستجو کرده و یکی از سایزهای **Small**، **Medium** یا **Large** را روی دسکتاپ قرار دهید.

---

## License

MIT © [DrPourya](https://github.com/DrPourya)
