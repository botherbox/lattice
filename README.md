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

- **自动补位**：布局是一条有序列表，分页只是按每页容量切片。建文件夹、隐藏或移除应用后，后面的图标自动跨页前移补上空位，页面永远整齐，不留空洞。
- **原生分页网格**：默认 7×5，可在设置中调整为 4–12 列、3–8 行；支持触控板与滚轮吸附翻页，也有竖向 A–Z / `#` 拼音字母分组视图。
- **文件夹与批量整理**：拖拽重叠建夹、拖入已有文件夹、拖出面板返回顶层、右键原地解散。按住 `Option` 进入抖动多选模式，可跨页勾选多个应用统一拖拽整理；支持一键「自动归类系统应用」和布局方案快照（原始布局 + 最多 3 条历史方案，随时切换还原）。
- **拼音实时搜索**：中文、全拼、拼音首字母、英文名与 Bundle ID 混合检索，兼容中文输入法组合态，打字即出结果。
- **自定义全局快捷键**：默认 `⌃⌥L`，可在设置中直接按下任意组合键或 `F1–F20` 功能键录入替换；点击 Dock 图标也可切换显示/隐藏。
- **贴合系统的体验**：打开时自动隐藏菜单栏、保持程序坞可见；展开文件夹时平滑隐藏程序坞，关闭后恢复；没有多余的状态栏常驻图标。
- **轻量安静**：原生 Swift 6 + AppKit/SwiftUI，零第三方依赖；收起 2 秒后释放视图与图标缓存，后台占用很低。
- **隐私友好**：不联网、无埋点，不需要辅助功能或录屏权限。布局数据只保存在本机 `~/Library/Application Support/Lattice/`，原子写入并保留最近 20 份备份，损坏时自动回退。
- **Liquid Glass 图标**：内置 Icon Composer 分层图标，支持浅色、深色、着色与透明玻璃外观。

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

布局与方案保存在 `~/Library/Application Support/Lattice/`（`layout.json` 与 `snapshots.json`），原子写入，自动保留最近 20 份历史备份。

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
