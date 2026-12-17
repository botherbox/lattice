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

- **Classic grid + A–Z view**: 7×5 paged grid by default (customizable 4–12 columns, 3–8 rows) with smooth trackpad and scroll-wheel paging, plus a vertical A–Z / `#` grouped view.
- **Automatic cross-page reflow**: create a folder, hide, or uninstall an app and icons on following pages automatically slide forward — no scattered empty slots left behind.
- **Option-key multi-select & batch drag**: hold `Option` to jiggle-select apps across pages, then drag them together into a folder, onto any icon to form a new folder, or straight to the very front/end. Right-click any folder to dissolve it in place.
- **One-click system grouping & snapshots**: organize built-in macOS apps into folders in one click; Lattice keeps your original layout and lets you save up to 3 extra layouts to switch back anytime.
- **Type-to-search with Pinyin**: start typing immediately to match English names, Chinese names, full Pinyin (`weixin`), or initials (`xtsz`), and press Return to launch.
- **Native feel & custom hotkey**: toggle with `⌃⌥L` (record any custom shortcut or `F1–F20` in Settings) or by clicking the Dock icon. The menu bar hides while open, the Dock slides away when expanding a folder, and no extra menu-bar icon is left behind.
- **Fast, offline, zero permissions**: pure native Swift under 3 MB with zero dependencies — no network access, no analytics, no Accessibility or Screen Recording permissions, and low idle memory.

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

Every release includes a SHA256 checksum and is built publicly by GitHub Actions from this repository's source; you can also build it from source below.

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

Layout and snapshots stay locally in `~/Library/Application Support/Lattice/` (`layout.json` and `snapshots.json`), keeping the last 20 backups with automatic fallback if a file is corrupted.

## License

[MIT](LICENSE)
