# 发布清单（维护者）

Lattice 没有 Apple 开发者账号、不做公证，分发靠 GitHub Release + Homebrew tap，信任靠公开源码、公开构建和校验和。

## 每次发版

1. 改版本号：`Info.plist` 的 `CFBundleShortVersionString`（如 `0.1.0`）和 `CFBundleVersion`（递增整数）；`build.sh` 里 `dist/<版本>/` 路径同步改。
2. 本地跑一遍：`bash build.sh && bash smoke.sh`，在 B 上打开新包确认能用。
3. 提交并打 tag 推送，GitHub Actions 会自动构建并发布 Release（zip + SHA256）：

   ```sh
   git add -A && git commit -m "release: v0.1.0"
   git tag v0.1.0
   git push origin main v0.1.0
   ```

   tag 版本必须和 `Info.plist` 一致，否则打包步骤会报错停下。
4. 到 Releases 页检查：zip 能下载、校验和文件在、说明里的首次打开步骤还在。
5. 更新 Homebrew tap：把 Release 里的 SHA256 填进 `homebrew-tap` 仓库 `Casks/lattice.rb` 的 `version` / `sha256` 并推送（模板见 `docs/homebrew/lattice.rb`）。

## 仓库设置（一次性）

- About 里填一句话描述和 topics：`macos`、`launcher`、`launchpad`、`swift`、`appkit`、`liquid-glass`。
- Social preview 上传一张带图标和界面截图的图，分享到社区时好看很多。
- README 顶部补一张界面截图或演示 GIF（在 B 上录：打开 → 翻页 → 建文件夹看自动补位 → 拼音搜索）。

## 推广顺序

1. 先在小范围试用（朋友、自己的机器跑一周），修掉崩溃和明显问题。
2. V2EX / 少数派 / 即刻发帖：讲清为什么做、特色、首次打开说明，附截图。
3. Reddit r/macapps、Show HN：用英文 README，同样附演示。
4. 功能稳定后再考虑 Product Hunt。
