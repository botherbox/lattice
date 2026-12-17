Lattice 图标分层素材（明亮暖橙定稿方向，2026-12-17）

文件：
- 01-background.png：满幅方形背景渐变（珊瑚红→橙→琥珀黄，左下→右上），无圆角、无阴影
- 02-tiles.png：八个宫格，透明底，带左下→右上整体渐变
- 03-arrow.png：右上箭头，透明底，外框与格子同尺寸
- 02-03-foreground-combined.png：宫格+箭头合并前景（Icon Composer 里只想放一层前景时用）
- preview-masked-DO-NOT-PACKAGE.png：模拟系统遮罩的预览图，仅供看效果，不要拿来打包

组装（Xcode 26+ Icon Composer）：
1. 新建 .icon，背景层放 01-background.png（或在 Icon Composer 里用同色渐变重建）
2. 前景放 02-tiles.png + 03-arrow.png 两层（或合并版一层）
3. 不要预切圆角、不要加阴影/发光，系统会自动生成圆角遮罩、层间阴影和 Liquid Glass 效果
4. 在各尺寸和深/浅色外观下检查一遍

色值（渐变停靠点）：
背景：#DC2841 → #F85C32 → #FC9623 → #FFCD37
宫格渐变（提亮后近似）：#FFE9DC → #FFF3E2 → #FFFBF0
箭头：#FFFCe1
