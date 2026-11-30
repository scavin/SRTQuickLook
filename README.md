# SRTQuickLook

一个现代、轻量的 macOS **Quick Look 字幕与歌词预览扩展**（macOS 14+，纯 Swift 零第三方依赖）。

融合了 [QLSubtitles](https://github.com/riccoyu/QLSubtitles) 的结构化时间轴表格阅读体验与现代 macOS `QLPreviewingController` 原生扩展架构：在 Finder 中选中字幕或歌词文件按下空格键，即可享受干净、快速、支持搜索与双语分层的预览体验。

## 核心特性

- **7 种主流字幕与歌词格式**：支持 `.srt`、`.vtt`、`.ass`、`.ssa`、`.lrc`、`.sub`（MicroDVD / SubViewer）、`.sbv`。
- **无工具栏的极简原生时间轴文档**：
  - 砍掉一切冗余顶部按钮与表头，左栏以淡色等宽数字对齐时间点（`00:01:12`），右栏展示清洗后的纯净台词。
  - 针对 `.ass` 自动过滤 `[V4+ Styles]` 头部、`{\pos\fad...}` 特效码、多层描边重复行与 `\p1` 矢量绘图指令，并自动合并同时间轴双语行。
- **多行/双语主副自然层级**：同一时间点包含多行/双语台词时，第一行使用系统主文本色（`13.5pt`），副行自动微调为次要文本色（`12pt`），一屏扫读清晰不乱。
- **自由划词与纯净复制**：支持鼠标跨行自由拖选任意文字；按 `⌘C` 复制时**自动剔除左侧时间轴**只保留纯净台词（右键菜单另附「拷贝（含时间轴）」，并原生支持 macOS 系统查询、翻译气泡与 `⌘F` 查找栏）。
- **Finder 风格静默底部状态栏**：仅保留底部 25pt 状态栏展示格式、条目总数、总时长、曲名/标题及无边框字符编码切换菜单。
- **中文/日韩老字幕防乱码**：自动识别 `UTF-8`、`UTF-16`、`UTF-32`、`GB18030`（含 GBK/GB2312）、`Big5`、`Shift-JIS`、`EUC-JP`、`EUC-KR`、`Windows-1252`，并提供顶栏编码下拉菜单手动重解码。
- **广泛兼容第三方播放器 UTI**：内置兼容 IINA、VLC、Infuse、MacWhisper、mpv、Aegisub 等常见软件注册的字幕 UTI，且设置 `LSHandlerRank = None`，**绝不抢占双击默认打开方式**。
- **无窗口静默容器**：无 Dock 图标、无后台常驻进程、无网络请求，安装即用。

## 下载安装

1. 前往 [Releases](https://github.com/scavin/SRTQuickLook/releases) 下载最新的 `SRTQuickLook-v1.0.0-macOS-universal.zip`（支持 Apple Silicon 与 Intel Mac，需 macOS 14.0+）。
2. 解压后将 `SRTQuickLook.app` 拖入 `/Applications`（应用程序）目录。
3. 由于未进行 Apple 付费公证，首次使用请在终端执行以下命令解除隔离属性并完成扩展静默注册：

```bash
xattr -cr /Applications/SRTQuickLook.app
open /Applications/SRTQuickLook.app
```

完成后，在 Finder 中选中任意支持的字幕文件按 **空格键** 即可预览（无窗口弹出，无后台常驻进程）。

## 从源码构建与本地安装

环境要求：macOS 14.0+ 与 Xcode（或 Command Line Tools）。

```bash
# 1. 运行解析器与编码识别单元测试
./scripts/test-parser.sh

# 2. 构建 Universal (arm64 + x86_64) 应用包并安装到 ~/Applications，自动完成注册
./scripts/install-local.sh
```

安装完成后，在 Finder 中打开本仓库的 `Examples/` 目录，选中任一示例文件（如 `bilingual-demo.srt`、`fansub-demo.ass`、`lyrics-demo.lrc`、`webvtt-demo.vtt`）按 **空格键** 即可预览。

## 命令行管理与排障

宿主可执行文件内置了扩展注册与状态检查子命令：

```bash
~/Applications/SRTQuickLook.app/Contents/MacOS/SRTQuickLook status      # 查看扩展注册与启用状态
~/Applications/SRTQuickLook.app/Contents/MacOS/SRTQuickLook register    # 重新注册扩展并刷新 Quick Look 缓存
~/Applications/SRTQuickLook.app/Contents/MacOS/SRTQuickLook ensure      # 仅在异常时自愈修复
~/Applications/SRTQuickLook.app/Contents/MacOS/SRTQuickLook unregister  # 注销扩展
```

如果安装后 Finder 仍使用旧缓存，可前往 **系统设置 → 通用 → 登录项与扩展 → 快速查看 (Quick Look)** 确认 **SRTQuickLook Preview** 已开启，或执行 `killall Finder` 刷新。

卸载命令：

```bash
./scripts/uninstall-local.sh
```

## Xcode 工程开发

项目同时提供 `project.yml`（XcodeGen 配置）与生成的 `SRTQuickLook.xcodeproj`，可直接用 Xcode 打开调试。

## License

[GPL-3.0](LICENSE)
