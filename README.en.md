# ExternalLight

[简体中文](README.md) · [Download for Mac](https://github.com/shindo687/external-light/releases/latest) · [Report a compatibility issue](https://github.com/shindo687/external-light/issues)

Control an external monitor’s hardware brightness from the menu bar or keyboard, even with the MacBook lid closed. ExternalLight writes to the monitor over DDC/CI. Quitting the app leaves the last brightness setting in place.

<img src="Docs/menu.png" alt="Menu bar control showing a U2777B at 90% with a brightness slider and shortcut hints" width="284">

## Controls

| Action | Result |
| --- | --- |
| <kbd>Control</kbd> + <kbd>Option</kbd> + <kbd>↓</kbd> | Dim by about five percentage points. Hold to repeat. |
| <kbd>Control</kbd> + <kbd>Option</kbd> + <kbd>↑</kbd> | Brighten by about five percentage points. Hold to repeat. |
| Click the sun icon | See the display name and the current brightness. Drag the slider for finer control. |
| Uncheck **启用快捷键** | Release the shortcuts while keeping the slider available. |
| Choose **重新检测显示器** | Scan for the display again and read its brightness. |
| Check **登录时启动** | Launch at login. Off by default. |

The interface is in Simplified Chinese. On a PC keyboard, try **Ctrl + Alt + arrow** if you use the default modifier mapping. The menu bar briefly shows the target percentage after each key press. Opening the menu refreshes the value from the monitor.

## Compatibility

- Apple silicon Mac, deployment target macOS 13 or later. Hardware reads and writes were tested on an M4 running macOS 26.6.2 with an AOC U2777B connected over HDMI in clamshell mode.
- The monitor must support and enable DDC/CI. The entire connection, including any dock or adapter, must carry DDC commands. A working video signal alone does not establish this.
- ExternalLight targets the first external screen in the macOS screen list and skips the built-in display. It retries detection on wake and display changes. This version has no per-display picker, software dimming or volume controls.

## Install

Download the `arm64.zip` file from [Releases](https://github.com/shindo687/external-light/releases/latest), unzip it and move **外屏亮度.app** to Applications. Open the app and look for the sun in the menu bar. There is no Dock window.

Release builds are ad hoc signed and have not been notarized by Apple. macOS may block the downloaded app. A SHA-256 file is provided for integrity checks. You can also build locally. No account, network connection or global keyboard monitoring is needed at runtime.

### Build from source

Install Xcode Command Line Tools on an Apple silicon Mac. The pinned m1ddc source is included.

```sh
git clone https://github.com/shindo687/external-light.git
cd external-light
make
open build/外屏亮度.app
```

## Troubleshooting

- **No brightness reading** — Choose **重新检测显示器**, check the monitor's DDC/CI setting and try a direct connection. The slider is enabled only after a valid reading.
- **Only the slider works** — Check **启用快捷键**, your modifier mapping and shortcut conflicts with other apps.
- **Verify a change** — Open the monitor’s own settings after using the slider, or run `make status` to read the current and maximum hardware values.

## Internals and tests

`Sources/Main.m` manages the status item and login settings. `Sources/LightControl.m` selects the display, handles hotkeys and coalesces slider events. `Sources/Transport.m` calls the bundled [m1ddc](https://github.com/waydabber/m1ddc) helper with an explicit display UUID. It writes VCP feature `0x10` and reads the brightness back. The helper relies on private macOS interfaces, so compatibility may change across OS updates.

| Command | What it does |
| --- | --- |
| `make test` | Check parsing, bounds and failure paths with a mock helper. No display required. |
| `make check-display` | Read a real display and check controller state without writing. |
| `make test-hardware` | **Temporarily changes brightness.** Quit the app first and keep the display connected. Requires maximum 100 and current value at least 10. Attempts to restore and verify the previous value. |
| `make package` | Build the app, run mock tests and generate a ZIP and SHA-256 file in `build/`. |

See [Vendor](Vendor/README.md) for the m1ddc revision and its MIT license. That license applies to m1ddc only.
