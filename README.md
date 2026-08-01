# PaneGrid

[日本語](README.ja.md)

PaneGrid is a lightweight, open-source window snapping utility for macOS. Hold **Shift** while dragging any window and drop it into one of your custom zones.

![PaneGrid snapping windows into custom zones](LP/images/en-slide1.png)

## Features

- Shift-drag snapping for windows from other applications
- Five starter layout templates
- A visual Zone Editor for splitting, duplicating, deleting, and adjusting zones
- Undo and redo while editing layouts
- Optional Control or Option activation in addition to Shift
- Adjustable zone spacing, overlay animation, and zone numbers
- Menu bar controls and launch at login
- Multi-display support based on the display under the pointer

## Requirements

- macOS 13 Ventura or later
- Accessibility permission

PaneGrid needs Accessibility access only to locate, move, and resize the window being dragged. It does not require administrator privileges.

## Install

Download the latest ZIP from [GitHub Releases](https://github.com/Unleash26/PaneGrid/releases/latest), unzip it, and move `PaneGrid.app` to `/Applications`.

The GitHub release is signed with a Developer ID certificate and notarized by Apple. After moving PaneGrid to Applications, open it normally and grant Accessibility access when prompted.

On first launch:

1. Open PaneGrid from Applications.
2. Grant PaneGrid access in **System Settings → Privacy & Security → Accessibility**.
3. Pick a layout from the menu bar.
4. Hold **Shift**, drag a window, and release it over a highlighted zone.

## Build from source

You need Xcode, the Xcode Command Line Tools, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
git clone https://github.com/Unleash26/PaneGrid.git
cd PaneGrid
./install_local.sh
```

The installer generates the Xcode project, creates a non-sandboxed local build, installs it at `/Applications/PaneGrid.app`, and launches it. If no Apple signing identity is available, it uses an ad-hoc signature and macOS may request Accessibility permission again after rebuilding.

For development:

```bash
xcodegen generate
open PaneGrid.xcodeproj
```

Use the `PaneGrid-LocalDev` scheme. The app target supports macOS 13+, while the current XCTest target requires macOS 14+ with Xcode 26.

## Privacy

PaneGrid contains no analytics SDK, advertising SDK, account system, or network client. It does not record keystrokes or window contents. Layouts and preferences are stored locally in `UserDefaults`.

The global event tap is listen-only: PaneGrid observes mouse and modifier events needed for snapping but does not alter or suppress them.

## Why it is not on the Mac App Store

PaneGrid uses macOS Accessibility APIs to move and resize windows from other applications. Its core functionality requires a non-sandboxed build, while Mac App Store apps must use App Sandbox. GitHub is therefore the primary distribution channel.

## Compatibility note

PaneGrid was previously named SnapZone. The bundle identifier remains `com.unleash.snapzone` so existing local users can retain saved layouts and Accessibility permission across the rename.

## Contributing

Issues and pull requests are welcome. Please keep changes focused, explain user-visible behavior, and run the test suite before submitting:

```bash
xcodebuild -project PaneGrid.xcodeproj \
  -scheme PaneGrid-LocalDev \
  -destination 'platform=macOS' \
  test
```

Report suspected vulnerabilities through the process in [SECURITY.md](SECURITY.md), not a public issue.

## License

PaneGrid is available under the [MIT License](LICENSE).
