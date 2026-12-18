<p align="center">
  <img src="assets/AppIcon.png" width="128" height="128" alt="StatusViewer Icon" />
</p>

<h1 align="center">StatusViewer</h1>

<p align="center">
  Lightweight, zero-privilege native SwiftUI macOS menu bar system monitor.<br />
  管理者権限（sudo / 特権ヘルパー）を一切使わずに動作する、軽量・ネイティブ SwiftUI 製の macOS メニューバーシステムモニター
</p>

## Features / 特徴

- **Zero Admin Privileges / 管理者権限不要**: Uses only standard read-only user-level macOS APIs (`Mach`, `sysctl`, `getifaddrs`, `libproc`, read-only `IOKit` / `IOHID` / `AppleSMC`). No `sudo`, no privileged helper tools, no `powermetrics`.
- **10 System Metric Modules / 全 10 項目のモニタリング**:
  - **CPU**: Total, User / System / Idle, per-core usage bars, sparkline
  - **GPU**: Device / Renderer / Tiler utilization, in-use & allocated memory
  - **Memory (RAM)**: Used / Total, pressure level, Wired / Compressed / Cached / Swap
  - **Network**: Upload (`↑`) / Download (`↓`) speed, active interface & local IP, session totals
  - **Disk (SSD)**: Remaining free space (`GB`), mounted volumes, Read / Write throughput
  - **Temperature / Thermal / Fans**: OS thermal state, Apple Silicon IOHID temperature sensors, read-only AppleSMC fan RPM (supports dual-fan MacBook Pro)
  - **Battery**: Charge %, charging state, remaining time, health %, cycle count, current wattage, AC adapter wattage, battery temperature
  - **Top Processes**: Top 5 user-owned processes by CPU or Memory
  - **System / Load**: Load Average (1m / 5m / 15m), Uptime, hardware model & macOS version
  - **Bluetooth Battery**: Connected Bluetooth peripheral battery percentages
- **Customizable UI / 自由なカスタマイズ**:
  - Toggle each module independently for **Menu Bar** and **Popover**
  - **Drag & Drop reordering** for both menu bar and popover order
  - **4 Menu Bar Styles** with visual pictogram selector: Stacked (2-row), Inline Text, Icon + Value, Mini Bar + Value
  - Configurable refresh interval (`1s` / `2s` / `3s` / `5s`) and **Launch at Login** toggle
- **10 Languages / 主要 10 言語対応**:
  - Auto-detects macOS language or switch live in-app: 日本語, English, 简体中文, 繁體中文, 한국어, Español, Français, Deutsch, Português, Italiano

## Requirements / 動作要件

- macOS 14.0+ (Apple Silicon / Swift 6)
- Xcode Command Line Tools (`swift`)

## Build & Install / ビルド & インストール

```bash
./scripts/build-app.sh
cp -R build/StatusViewer.app /Applications/
open /Applications/StatusViewer.app
```

> Tip: Hold **⌘ (Command)** and drag StatusViewer in the menu bar to move it toward the right side so macOS won't hide it behind the notch. Its position is automatically remembered (`autosaveName`).

## License

MIT
