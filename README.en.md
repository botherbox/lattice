<p align="center">
  <img src="Artwork/Lattice.png" width="128" alt="Lattice icon">
</p>

<h1 align="center">Lattice</h1>

<p align="center">
  A native paged app launcher for macOS 26 and later.<br>
  Full-screen grid, folders, drag-to-organize, and pinyin search — open, find, launch.
</p>

<p align="center">
  <a href="https://github.com/botherbox/lattice/releases/latest">Download</a> ·
  <a href="README.md">简体中文</a> ·
  <a href="https://github.com/botherbox/lattice/issues">Issues</a>
</p>

![Lattice demo: open, page, folder with auto-fill, pinyin search](Artwork/demo.gif)

> Requires an Apple silicon Mac running macOS 26 or later.

## Features

- **Auto-fill layout**: your apps form one ordered list and pages are just slices of it. Create a folder, hide or remove an app, and everything behind it slides forward across pages — no gaps left behind.
- **Native paged grid**: 7×5 by default, adjustable from 4–12 columns and 3–8 rows; trackpad and scroll-wheel page snapping, plus a vertical A–Z / `#` pinyin index view.
- **Folders and batch organizing**: drag onto an icon to create a folder, drag in and out, right-click to dissolve in place. Hold `Option` for jiggle multi-select across pages and drag the whole selection at once. One-click grouping for system apps, and layout snapshots (original layout plus up to 3 saved schemes).
- **Instant search**: Chinese names, full pinyin, pinyin initials, English names, and bundle IDs, with proper IME composition support.
- **Custom global hotkey**: `⌃⌥L` by default; record any key combination or `F1–F20` in Settings. Clicking the Dock icon toggles Lattice too.
- **Feels like part of macOS**: menu bar hides while Lattice is open, the Dock stays visible and politely steps aside when a folder expands, and there is no extra menu-bar icon.
- **Lightweight**: native Swift 6 with AppKit/SwiftUI and zero third-party dependencies; views and icon caches are released two seconds after closing.
- **Private by design**: no network access, no analytics, no Accessibility or Screen Recording permission. Layout data stays in `~/Library/Application Support/Lattice/`, written atomically with the last 20 backups kept.
- **Liquid Glass icon**: layered Icon Composer artwork with light, dark, tinted, and clear appearances.

## Install

### Prebuilt download

Grab `Lattice-<version>.zip` from [Releases](https://github.com/botherbox/lattice/releases/latest), unzip, and move `Lattice.app` to your Applications folder.

Lattice is a personal open-source project and is not yet notarized through the Apple Developer Program, so macOS will warn about an unverified developer on first launch. Allow it once and it opens normally from then on:

1. Double-click `Lattice.app` and click **Done** in the dialog.
2. Open **System Settings → Privacy & Security**, find Lattice under **Security**, click **Open Anyway**, and confirm with Touch ID or your password.

Or remove the quarantine flag in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Lattice.app
```

Every release includes a SHA256 checksum and is built publicly by GitHub Actions from this repository's source. If you prefer, build it yourself:

### Homebrew

```sh
brew tap botherbox/tap
brew install --cask botherbox/tap/lattice
```

### Build from source

Requires Xcode with the macOS 26+ SDK and `actool`:

```sh
git clone https://github.com/botherbox/lattice.git
cd lattice
bash build.sh        # unit tests + release build + icon compile + ad-hoc signing
open dist/0.1.0/Lattice.app
```

`bash smoke.sh` runs off-screen end-to-end checks with isolated test data; `bash profile.sh` samples memory and hotkey behavior.

## Data

Layout and snapshots live in `~/Library/Application Support/Lattice/` (`layout.json`, `snapshots.json`), written atomically with the last 20 backups retained.

## License

[MIT](LICENSE)
