# MeterBar

MeterBar shows CPU usage, memory usage, download and upload speeds, and available disk space in the macOS menu bar. It uses Swift 6, AppKit, and SwiftUI with no third-party dependencies.

<img src="Docs/menu-bar.png" width="327" alt="Sample menu bar showing CPU, memory, download, upload, and free disk space in percent and GB">

Click the readings to see the last minute of activity and your local and remote IP addresses. Click either address to copy it. Use the sliders button to choose which readings stay in the menu bar. The panel always shows all four metrics, even in icon-only mode. Your choice persists across launches.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Docs/panel-dark.png">
  <img src="Docs/panel-light.png" width="348" alt="MeterBar panel with example CPU, memory and network charts, startup disk capacity, and an Activity Monitor shortcut">
</picture>

## Run

Requires macOS 14 or later and Xcode with Swift 6 support. Open **MeterBar.xcodeproj**, select the **MeterBar** scheme and **My Mac**, and press **⌘R**. The app appears in the menu bar and has no Dock icon. Click the readings and choose **Quit MeterBar** to exit.

To build and launch a locally signed release from Terminal, run these commands from the repository root.

```sh
xcodebuild -project MeterBar.xcodeproj -scheme MeterBar -configuration Release \
  -destination 'generic/platform=macOS' CONFIGURATION_BUILD_DIR="$PWD/build" build
open build/MeterBar.app
```

## Readings

| Metric | Measurement |
| --- | --- |
| CPU | Share of elapsed CPU ticks spent in user, system, and nice states across all cores. 100% means all cores are busy. |
| Memory | Non-purgeable anonymous pages, wired pages, and physical storage used for compressed pages, divided by installed RAM. Cached files are excluded. |
| Network | Bytes per second across active Wi-Fi and Ethernet interfaces (`en*`). ↓ is download and ↑ is upload. Excluding loopback and tunnel interfaces avoids counting VPN traffic twice. |
| Free disk | Available space on the startup volume, shown as a percentage and a byte count. Finder may report more space if it includes purgeable files. The blue bar shows the used fraction. |

CPU, memory, and network refresh about once per second. Disk capacity refreshes every 15 seconds. A dash means a reading is unavailable or waiting for a second sample, such as just after wake. The network graphs scale independently to show changes in each direction.

MeterBar keeps up to 60 readings in memory. It reads local system counters without capturing packets or sending telemetry.

## IP addresses

**Local IP** comes from the Mac’s Wi-Fi or Ethernet configuration. MeterBar prefers IPv4 and falls back to IPv6. **Remote IP** is the address your [Staticflare](https://github.com/mmaxim/staticflare) server sees, which may be a VPN exit address.

Open the sliders menu and choose **Set server…** to add or edit the Staticflare client’s full `/info` URL. Press **⌘V** to paste into the selection or click **Paste** to replace the entire address.

Click **Test** to see the IP returned by the URL in the field. Editing the URL clears the result. Only **Save** changes the configured server. If no URL is saved in the app’s preferences, MeterBar also checks the `STATICFLARE_IPURL` environment variable.

MeterBar makes a GET request when the panel opens with a configured server, when you save a server, or when you click **Retry** or **Test**. It expects JSON such as `{"RemoteIP":"203.0.113.42"}`. It clears both readings when the panel closes. The local address works without a server.

MeterBar accepts HTTP and HTTPS URLs for any host. You can change servers without rebuilding. Older `Config/Local.xcconfig` files are ignored.

The shared [Info.plist](Config/Info.plist) enables [NSAllowsArbitraryLoads](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowsarbitraryloads) for the whole app. Prefer HTTPS when available. Plain HTTP leaves the IP lookup unencrypted and the response can be altered in transit.

## Tests

```sh
xcodebuild -project MeterBar.xcodeproj -scheme MeterBar -destination 'platform=macOS' test
```

The tests cover CPU counter wraparound, memory accounting, network changes, IP selection, Staticflare response parsing, disk capacity, display units, and live sampling on the host Mac.
