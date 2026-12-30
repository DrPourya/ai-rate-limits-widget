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
  <strong>English</strong> · <a href="#-راهنمای-کامل-فارسی"><strong>فارسی (راهنمای کامل)</strong></a>
</p>

<p align="center">
  <img src="assets/hero_banner.jpg" alt="AI Rate Limits macOS WidgetKit & Menu Bar Preview" width="100%" />
</p>

---

## Features

- **Native macOS WidgetKit Extension** — Add directly from the macOS **Edit Widgets** gallery onto your **Desktop** or **Notification Center**:
  - **Small:** Compact overview of active agents with progress bars and primary percentages.
  - **Medium:** Three-column card displaying `5h` and `Weekly` windows plus reset countdowns (`↺ 3h 10m`).
  - **Large:** Full dashboard showing every quota bucket, including **Gemini** and **Claude/GPT** groups in Antigravity (up to 6 enabled agents).
- **Liquid Glass UI** — Uses native macOS **Liquid Glass** (`.glassEffect`) on macOS 26+ with a layered translucent frosted-glass fallback on macOS 14–15.
- **Configurable Menu Bar (`LSUIElement`)** — Defaults to a minimal **icon-only** menu bar item; switch anytime in **Settings → نمایش منوبار** between *Icon Only* and *Icon + Percentages*.
- **Per-Agent Enable / Disable Toggles** — Toggle any agent on or off directly from the **Agents (ایجنت‌ها)** menu; disabled agents stop polling and are hidden from both the popover and native WidgetKit widgets.
- **Remaining / Used Toggle** — Switch instantly between remaining quota and used percentage.
- **Smart Auto-Refresh & Reset Countdowns** — Updates automatically (configurable 2–10 min) and pushes fresh snapshots to the WidgetKit extension via a shared **App Group** container.
- **Privacy-First & Zero Manual API Keys** — Reuses the CLIs and local credentials you are already signed into on your Mac.

## Supported Providers

| Provider | Default | How quota is fetched | Windows shown |
| :--- | :---: | :--- | :--- |
| **Codex** (`CDX`) | On | Live Codex OAuth API (`~/.codex/auth.json`) with fallback to local session logs (`~/.codex/sessions/**/rollout-*.jsonl`) | `5h Window`, `Weekly` |
| **Claude Code** (`CLD`) | On | Anthropic OAuth usage endpoint using macOS Keychain (`Claude Code-credentials`) or `~/.claude/.credentials.json` (with `429` backoff, caching & automatic `proxyguard` HTTP proxy detection) | `5h Window`, `Weekly (All)`, `Weekly (Sonnet)`, `Weekly (Opus)` |
| **Antigravity** (`AGY`) | On | Official `agy usage --json` CLI command (`~/.gemini/bin/agy`) | `Gemini · 5h`, `Gemini · Weekly`, `Claude/GPT · 5h`, `Claude/GPT · Weekly` |
| **GitHub Copilot** (`CPL`) | Toggle | `gh api /copilot_internal/user` using your existing `gh` CLI login | `Chat`, `Completions`, `Premium` |
| **Cursor** (`CSR`) | Toggle | Reads local Cursor auth token from `state.vscdb` and queries usage summary | `Monthly Plan` |
| **Gemini CLI** (`GEM`) | Toggle | Reads `~/.gemini/oauth_creds.json` and queries user quota buckets | Per-model buckets |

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
│   │       └── MenuBarView.swift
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

## 🇮🇷 راهنمای کامل فارسی

اپ **AI Rate Limits** یک ابزار سبک نیتیو مک (اپلیکیشن منوبار + اکستنشن رسمی **WidgetKit**) است که میزان ریت‌لیمیت و سهمیهٔ **Codex**، **Claude Code** و **Antigravity** را به‌صورت یکجا در نوار منوی مک، دسکتاپ و مرکز اعلان (Notification Center) نمایش می‌دهد.

### ویژگی‌ها
- **ویجت نیتیو WidgetKit مک:** قابل افزودن مستقیم از گالری **Edit Widgets** به دسکتاپ یا Notification Center در ۳ اندازه:
  - **Small:** نمایش خلاصهٔ درصد و نوار پیشرفت ایجنت‌های فعال.
  - **Medium:** کارت سه‌ستونه با پنجره‌های `5h` و `Weekly` همراه با تایمر ریست (`↺`).
  - **Large:** داشبورد کامل با نمایش همهٔ پنجره‌ها، از جمله گروه‌های **Gemini** و **Claude/GPT** در Antigravity (تا ۶ ایجنت فعال).
- **ظاهر Liquid Glass:** استفاده از افکت رسمی **Liquid Glass** (`.glassEffect`) در macOS 26+ و حالت شیشه‌ای مات چندلایه در macOS 14–15.
- **منوبار قابل تنظیم (`LSUIElement`):** به‌صورت پیش‌فرض فقط یک آیکون تمیز در منوبار نمایش می‌دهد؛ از مسیر **تنظیمات → نمایش منوبار** می‌توانید بین **فقط آیکون** و **آیکون + درصد** جابه‌جا شوید.
- **خاموش و روشن کردن هر ایجنت:** از منوی **ایجنت‌ها** می‌توانید هر ایجنت را جداگانه فعال یا غیرفعال کنید تا از منوبار و ویجت مخفی شود.
- **سوییچ نمایش باقیمانده / مصرف‌شده:** امکان تغییر آنی بین درصد باقیمانده و درصد مصرف‌شده.
- **بروزرسانی خودکار و هوشمند:** بازهٔ بروزرسانی قابل تنظیم (۲ تا ۱۰ دقیقه) و همگام‌سازی لحظه‌ای با ویجت از طریق **App Group** مشترک.
- **بدون نیاز به وارد کردن دستی API Key:** از لاگین‌ها و CLIهای موجود روی سیستم شما استفاده می‌کند.

### سرویس‌های پشتیبانی‌شده

| سرویس | پیش‌فرض | روش دریافت سهمیه | پنجره‌های نمایشی |
| :--- | :---: | :--- | :--- |
| **Codex** (`CDX`) | فعال | API رسمی OAuth (`~/.codex/auth.json`) با فال‌بک خودکار به لاگ‌های نشست محلی (`~/.codex/sessions/**/rollout-*.jsonl`) | `5h Window`, `Weekly` |
| **Claude Code** (`CLD`) | فعال | اندپوینت OAuth کلاد با خواندن توکن از Keychain (`Claude Code-credentials`) یا `~/.claude/.credentials.json` (همراه با کش هوشمند، مدیریت خطای `429` و تشخیص خودکار پروکسی `proxyguard`) | `5h Window`, `Weekly (All)`, `Weekly (Sonnet)`, `Weekly (Opus)` |
| **Antigravity** (`AGY`) | فعال | اجرای دستور رسمی `agy usage --json` از مسیر `~/.gemini/bin/agy` | `Gemini · 5h`, `Gemini · Weekly`, `Claude/GPT · 5h`, `Claude/GPT · Weekly` |
| **GitHub Copilot** (`CPL`) | اختیاری | دستور `gh api /copilot_internal/user` با استفاده از لاگین فعلی `gh` | `Chat`, `Completions`, `Premium` |
| **Cursor** (`CSR`) | اختیاری | خواندن توکن محلی از `state.vscdb` و استعلام سهمیه ماهانه | `Monthly Plan` |
| **Gemini CLI** (`GEM`) | اختیاری | خواندن `~/.gemini/oauth_creds.json` و استعلام سهمیه مدل‌ها | سهمیه هر مدل |

### نصب (روش پیشنهادی با DMG)
1. فایل نصبی **`AI-Rate-Limits-1.0.0.dmg`** را از صفحهٔ [Releases](../../releases) دانلود کنید.
2. فایل `.dmg` را باز کرده و **`RateLimitWidget.app`** را داخل پوشهٔ **`Applications`** بکشید.
3. اپلیکیشن **`RateLimitWidget`** را از Applications اجرا کنید تا آیکون آن در منوبار مک نمایش داده شود.
4. اگر مک برای دسترسی به `Claude Code-credentials` در Keychain اجازه خواست، روی **Always Allow** کلیک کنید.

### افزودن ویجت نیتیو به دسکتاپ یا مرکز اعلان
1. روی فضای خالی دسکتاپ کلیک راست کنید و **Edit Widgets...** را انتخاب کنید (یا از Notification Center روی **Edit Widgets** بزنید).
2. عبارت **`AI Rate Limits`** را جستجو کنید.
3. یکی از سایزهای **Small**، **Medium** یا **Large** را روی دسکتاپ یا Notification Center بکشید.

### بیلد از سورس
پیش‌نیازها:
- macOS 14.0+ (Sonoma یا جدیدتر)
- Xcode 15+ (تست‌شده روی Xcode 27.2)
- ابزار [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

```bash
git clone https://github.com/DrPourya/ai-rate-limits-widget.git
cd ai-rate-limits-widget

# 1. مقدار DEVELOPMENT_TEAM را در project.yml و appGroupID را در این سه فایل با Team ID خود جایگزین کنید:
#    - Sources/Shared/SharedQuotaStore.swift
#    - Config/RateLimitWidget.entitlements
#    - Config/RateLimitWidgetExtension.entitlements

# 2. ساخت پروژهٔ Xcode
xcodegen generate

# 3. بیلد نسخهٔ Release همراه با اکستنشن WidgetKit
xcodebuild -project RateLimitWidget.xcodeproj \
  -scheme RateLimitWidget \
  -configuration Release \
  build
```

### چرا هم اپ منوبار و هم اکستنشن WidgetKit؟
ویجت‌های نیتیو مک (`WidgetKit`) داخل Sandbox سخت‌گیرانهٔ macOS اجرا می‌شوند و اجازهٔ اجرای مستقیم CLIهای خارجی (مثل `agy`) یا خواندن فایل‌های نشست در پوشهٔ Home را ندارند. بنابراین اپ سبک منوبار دادهٔ تازه را می‌گیرد، در کانتینر مشترک **App Group** ذخیره می‌کند و بلافاصله با `WidgetCenter.shared.reloadAllTimelines()` ویجت را بروز می‌کند.

### عیب‌یابی
- **ویجت بلافاصله پس از نصب در Edit Widgets دیده نمی‌شود:**  
  دستورهای زیر را در ترمینال اجرا کرده و Edit Widgets را دوباره باز کنید:
  ```bash
  /System/Library/Frameworks/CoreServices.framework/Versions/Current/Frameworks/LaunchServices.framework/Versions/Current/Support/lsregister -f -R /Applications/RateLimitWidget.app
  pluginkit -a /Applications/RateLimitWidget.app/Contents/PlugIns/RateLimitWidgetExtension.appex
  ```
- **خطای منقضی شدن توکن Claude (`401`):**  
  یک‌بار دستور `claude` را در ترمینال اجرا کنید تا توکن OAuth تازه‌سازی شود، سپس در منوبار دکمهٔ **Refresh** را بزنید.
- **هشدار Gatekeeper هنگام باز کردن فایل DMG دانلودشده:**  
  روی `RateLimitWidget.app` کلیک راست کنید → **Open** را بزنید، یا دستور زیر را اجرا کنید:
  ```bash
  xattr -cr /Applications/RateLimitWidget.app
  ```

---

## License

MIT © [DrPourya](https://github.com/DrPourya)
