<div align="center">

# Solis macOS Widget

Native WidgetKit widget for the macOS Desktop and Notification Center that shows your home battery charge (%) and live solar production (W / kW) from Home Assistant.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)
![Swift 5.9](https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white)
![WidgetKit](https://img.shields.io/badge/WidgetKit-Small%20%26%20Medium-0A84FF)
![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)

[Preview](#preview) • [Features](#features) • [Quick Install](#quick-install) • [Configuration](#configuration) • [Architecture](#architecture)

</div>

---

## Preview

<p align="center">
  <img src="assets/widget-preview.png" alt="Solis macOS Widget Preview (Small and Medium)" width="640" />
</p>

## Features

- Runs natively on the macOS Desktop and Notification Center in Small and Medium sizes.
- Builds and installs locally with *Sign to Run Locally* (`-`) and App Sandbox enabled, without a paid Apple Developer account.
- Updates every 5 minutes and includes a manual refresh button (`↻`) on the widget via `AppIntents`.
- Defaults to Solis S6-EH1P entities (`sensor.solis_s6_eh1p_battery_soc` and `sensor.solis_s6_eh1p_total_pv_power`), and lets you change either entity ID in the app for any Home Assistant inverter.
- Displays a circular battery ring (green ≥50%, amber 20–49%, red <20%) and a solar output bar.

## Requirements

- macOS 14.0+
- Xcode (full `Xcode.app` from the Mac App Store, with `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`)
- XcodeGen (`brew install xcodegen`)

## Quick Install

```bash
git clone https://github.com/nidr0x/solis-macos-widget.git
cd solis-macos-widget
./install.sh
```

`install.sh` generates `SolisWidget.xcodeproj`, compiles the Release build with local ad-hoc signing, installs `/Applications/SolisWidget.app`, registers the WidgetKit extension, and opens the settings window.

## Configuration

1. In Home Assistant, open **Profile → Security → Long-Lived Access Tokens** (or go directly to `https://<your-ha-url>/profile/security`) and create a token.
2. In the **Solis Widget** window, fill in:
   - Your Home Assistant URL (for example, `http://homeassistant.local:8123` or `https://ha.example.com`).
   - Your Long-Lived Access Token.
   - Custom battery (%) and solar power (W/kW) entity IDs if you use a different inverter.
3. Click **Test connection** and **Save & update widget**.
4. Right-click the macOS Desktop, choose **Edit Widgets…**, search for **Solis**, and drag the **Small** or **Medium** widget onto the desktop.

> [!NOTE]
> Settings are saved locally to `~/.solis-widget/config.json` with `0600` permissions so the sandboxed app and the WidgetKit extension can share them without an Apple Developer Team ID for App Groups.

## Architecture

- `App/`: SwiftUI macOS app for configuring Home Assistant and testing the connection.
- `Widget/`: `WidgetKit` extension (`systemSmall` and `systemMedium`) with `RefreshSolisWidgetIntent`.
- `Shared/`: Async `URLSession` Home Assistant REST client and shared local config storage.
- `project.yml`: XcodeGen specification for both targets and sandbox entitlements.
- `install.sh`: Build, local signing, installation, and plugin registration script.

## License

MIT. See [LICENSE](LICENSE).
