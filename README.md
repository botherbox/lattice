<p align="center">
  <img src="Artwork/Lattice.png" width="128" alt="Lattice 图标">
</p>

<h1 align="center">Lattice</h1>

<p align="center">
  为 macOS 26 及更新版本打造的原生分页应用启动器。<br>
  全屏宫格、文件夹、拖拽整理、拼音搜索——打开、找到、启动，一气呵成。
</p>

<p align="center">
  <a href="https://github.com/botherbox/lattice/releases/latest">下载最新版</a> ·
  <a href="README.en.md">English</a> ·
  <a href="https://github.com/botherbox/lattice/issues">反馈问题</a>
</p>

![Lattice 实机演示（打开 → 翻页 → 建文件夹与跨页自动补位 → 拼音搜索）](Artwork/demo.gif)

> 系统要求：Apple 芯片 Mac，macOS 26 或更新版本。

## 特色

- **经典宫格 + 字母视图**：默认 7×5 分页网格（可调 4–12 列、3–8 行），支持触控板与滚轮顺滑翻页，也可一键切换至 A–Z / `#` 竖向拼音分组。
- **跨页自动补位**：建文件夹、隐藏或卸载应用后，后页图标自动前移填补空位，页面始终紧凑整齐。
- **Option 抖动多选与批量整理**：按住 `Option` 进入抖动勾选模式，可跨页多选应用，一次拖入文件夹、原地新建文件夹，或直接移至最前/最后；文件夹支持右键原地解散。
- **一键归类与布局快照**：一键将系统内置应用按类别整理进文件夹；自动保留整理前的原始布局，并支持额外保存 3 套方案随时切换。
- **即打即搜，原生支持拼音**：打开后直接打字即可检索，支持中文、全拼（如 `weixin`）、拼音首字母（如 `xtsz`）与英文名，回车即启动。
- **顺手的呼出与原生手感**：默认 `⌃⌥L` 呼出（设置内按键自由录制，也支持点击程序坞图标切换）；打开时自动隐藏菜单栏，展开文件夹时程序坞平滑退让，顶部不留多余状态栏图标。
- **轻量、离线、零权限**：纯原生 Swift 构建，不足 3 MB、无第三方依赖；不联网、无埋点，无需辅助功能或录屏权限，后台自动释放缓存保持低占用。

## 安装

### 下载预编译版

到 [Releases](https://github.com/botherbox/lattice/releases/latest) 下载 `Lattice-<版本号>.zip`，解压后把 `Lattice.app` 拖进「应用程序」文件夹。

Lattice 是个人开源项目，尚未加入 Apple 开发者计划，因此没有经过 Apple 公证。第一次打开时 macOS 会提示无法验证开发者，按下面两步放行即可，之后双击就能正常打开：

1. 双击 `Lattice.app`，在弹窗中点「完成」。
2. 打开「系统设置 → 隐私与安全性」，在「安全性」一节找到 Lattice，点「仍要打开」，用触控 ID 或密码确认。

也可以用终端去掉隔离标记：

```sh
xattr -dr com.apple.quarantine /Applications/Lattice.app
```

每个 Release 都附带 SHA256 校验文件，并由 GitHub Actions 从本仓库源码公开构建，你可以核对下载包与源码的对应关系；介意的话也可以按下文自己编译。

### Homebrew

```sh
brew tap botherbox/tap
brew install --cask botherbox/tap/lattice
```

### 从源码构建

需要安装 Xcode（含 macOS 26+ SDK 与 `actool`）：

```sh
git clone https://github.com/botherbox/lattice.git
cd lattice
bash build.sh        # 单元测试 + Release 构建 + 编译图标 + 本地临时签名
open dist/0.1.0/Lattice.app
```

其他脚本：`bash smoke.sh` 离屏端到端校验（隔离测试数据，不改动本机布局）；`bash profile.sh` 内存与热键采样。

## 数据存储

布局与方案保存在本机 `~/Library/Application Support/Lattice/`（`layout.json` 与 `snapshots.json`），自动保留最近 20 份历史备份，文件损坏时自动回退。

## 目录结构

```text
.
├── Package.swift                  # SwiftPM 清单（Engine / Launch / EngineTests）
├── Info.plist                     # Bundle 元信息与 Liquid Glass 图标配置
├── Artwork/
│   └── Lattice.icon/              # Icon Composer 分层图标与素材
├── Sources/
│   ├── Engine/                    # 纯逻辑引擎（布局、拖拽几何、搜索、分组、快照、原子存储）
│   └── Launch/                    # AppKit/SwiftUI 运行时、扫描、动画、热键与离屏校验
├── Tests/EngineTests/             # Engine 单元测试
└── build.sh / smoke.sh / profile.sh
```

## 许可证

[MIT](LICENSE)
