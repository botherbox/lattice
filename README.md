# Lattice

面向 Apple 芯片的原生 macOS 分页应用启动器，使用 Swift 6、AppKit、SwiftUI 与 SwiftPM 从零构建。最低部署版本 macOS 26，零第三方依赖，不联网，无需辅助功能或录屏权限。

## 效果演示

![Lattice 实机演示（打开 → 翻页 → 建文件夹与跨页自动补位 → 拼音搜索）](Artwork/demo.gif)

## 核心特性

- **原生分页网格与竖向字母分组**：默认 7×5 分页网格（设置中可调 4–12 列、3–8 行），支持触控板/滚轮吸附翻页与竖向 A–Z / `#` 拼音字母分组视图。
- **桌面级系统体验**：打开主界面时自动隐藏顶部菜单栏并保持程序坞可见；展开文件夹时平滑隐藏程序坞，关闭后恢复；点击 Dock 图标可切换显示/隐藏；无顶部状态栏多余常驻图标。
- **文件夹与 Option 抖动多选批量整理**：
  - 拖拽重叠建夹、拖入已有文件夹、拖出面板返回顶层、右键文件夹支持重命名与**原地解散**。
  - 按住 `Option` 进入抖动勾选模式，可跨页多选应用并统一拖拽：拖入文件夹、拖到任意图标原地建夹、拖到首页首位前插入最前、拖到当前页尾位后追加至末尾。
  - 支持一键「自动归类系统应用」与「布局方案」快照（保留原始布局 + 最多 3 条历史方案）。
- **多语言与拼音实时搜索**：支持中文、全拼、拼音首字母、英文名与 Bundle ID 混合检索，兼容中文输入法组合态。
- **自定义全局快捷键**：默认 `⌃⌥L`（Control + Option + L），可在设置中直接按下任意组合键或功能键 `F1–F20` 录入替换。
- **macOS 26+ Liquid Glass 分层图标**：内置 Xcode Icon Composer `.icon` 分层图标包（`Artwork/Lattice.icon`），支持浅色、深色、着色与透明玻璃外观。

## 目录结构

```text
.
├── Package.swift                  # SwiftPM 清单（Engine / Launch / EngineTests）
├── Info.plist                     # Bundle 元信息、版本 0.1.0、Liquid Glass 图标配置
├── Artwork/
│   ├── demo.gif                   # 实机功能演示动图
│   └── Lattice.icon/              # Icon Composer 分层 Liquid Glass 图标与素材
├── Sources/
│   ├── Engine/                    # 纯逻辑引擎（布局、拖拽几何、搜索、分组、快照、原子存储）
│   └── Launch/                    # 原生 AppKit/SwiftUI 运行时、扫描、动画、热键与离屏校验
├── Tests/EngineTests/             # 33 项 Engine 单元测试
└── build.sh / smoke.sh / profile.sh / archive.sh
```

## 本地构建与验证

需安装 Xcode（含 macOS 26+ SDK 与 `actool`）：

```sh
# 单元测试 + Release 构建 + 编译 Liquid Glass 图标 + 本地临时签名
bash build.sh
open dist/0.1.0/Lattice.app

# 离屏端到端校验（隔离测试数据，不改动本机布局）
bash smoke.sh

# 内存占用与热键采样
bash profile.sh
```

## 数据存储

- 布局与方案保存在 `~/Library/Application Support/Lattice/`（`layout.json` 与 `snapshots.json`），采用原子写入并自动保留最近 20 份历史备份，损坏时自动回退。
- 收起主界面 2 秒后自动释放视图与图标缓存以控制后台内存占用，仅保留低清模糊壁纸缓存用于瞬时重开。

## 公开发布签名与公证（可选）

本地自用直接使用 `build.sh` 生成的临时签名即可。若需公开发布，使用 Developer ID Application 证书签名并公证：

```sh
bash build.sh
APP=dist/0.1.0/Lattice.app
IDENTITY='Developer ID Application: Your Name (TEAMID)'
codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
codesign --verify --strict --verbose=2 "$APP"
ditto -c -k --keepParent "$APP" dist/Lattice-submit.zip
xcrun notarytool submit dist/Lattice-submit.zip --keychain-profile LatticeNotary --wait
xcrun stapler staple "$APP"
spctl --assess --type execute --verbose=4 "$APP"
```
