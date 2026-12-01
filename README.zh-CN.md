# SRTQuickLook

[English](README.md) · [简体中文](README.zh-CN.md)

一个极简、原生的 macOS **Quick Look 字幕与歌词预览扩展**（macOS 14+，纯 Swift 与原生 AppKit 实现，零第三方依赖）。

在 Finder 中选中任意字幕或歌词文件按下 **空格键**，即可直接浏览干净的时间轴与台词——告别繁杂的样式表头部、特效代码与老字幕乱码。

## 核心特性

- **8 种主流字幕与歌词格式**：支持 `.srt`、`.vtt`、`.ass`、`.ssa`、`.smi` / `.sami`（韩国 SAMI）、`.lrc`、`.sub`（MicroDVD / SubViewer）、`.sbv`。
- **无工具栏的极简原生时间轴文档**：
  - 砍掉一切冗余顶部按钮与表头，左栏以淡色等宽数字对齐时间点（`00:01:12`），右栏展示清洗后的纯净台词。
  - **一键纯享台词模式**：直接点击底部状态栏的 **「时长」** 即可隐藏或恢复左侧时间轴，并自动记忆你的偏好。
  - 针对 `.ass` 自动过滤 `[V4+ Styles]` 头部、`{\pos\fad...}` 特效码、多层描边重复行与 `\p1` 矢量绘图指令，并自动合并同时间轴双语行。
- **多行/双语主副自然层级**：同一时间点包含多行/双语台词时，第一行使用系统主文本色（`13.5pt`），副行自动微调为次要文本色（`12pt`），一屏扫读清晰不乱。
- **自由划词与纯净复制**：支持鼠标跨行自由拖选任意文字；按 `⌘C` 复制时**自动剔除左侧时间轴**只保留纯净台词（右键菜单另附「拷贝（含时间轴）」，并原生支持 macOS 系统查询、翻译气泡与 `⌘F` 查找栏）。
- **全球老字幕编码自动识别**：自动识别 `UTF-8`、`UTF-16`、`UTF-32`、`GB18030`（简中）、`Big5`（繁中）、`Shift-JIS` / `EUC-JP`（日文）、`CP949 / EUC-KR`（韩文）、`Windows-1251`（俄文西里尔）、`Windows-1250`（中东欧）、`Windows-1252`（西欧）、`Windows-1254`（土耳其文）、`Windows-1256`（阿拉伯文，含 RTL 排版保护），并在底部状态栏提供手动编码切换菜单。
- **界面语言跟随系统**：状态栏与菜单自动匹配 macOS 系统语言（支持简中、繁中、英、日、韩、西、葡、俄、阿、法、德、土、波兰语）。
- **广泛兼容第三方播放器 UTI 且静默轻量**：内置兼容 IINA、VLC、Infuse、MacWhisper、mpv、Aegisub 等常见软件注册的字幕 UTI，设置 `LSHandlerRank = None` **绝不抢占双击默认打开方式**；无 Dock 图标、无后台常驻进程、无网络请求。

## 下载安装

1. 前往 [Releases](https://github.com/scavin/SRTQuickLook/releases) 下载最新的 Universal 安装包（支持 Apple Silicon 与 Intel Mac，体积约 235 KB，需 macOS 14.0+）。
2. 解压后将 `SRTQuickLook.app` 拖入 `/Applications`（应用程序）目录。
3. 由于未进行 Apple 付费公证，首次使用请在终端执行以下命令解除隔离属性并完成扩展静默注册：

```bash
xattr -cr /Applications/SRTQuickLook.app
open /Applications/SRTQuickLook.app
```

完成后，在 Finder 中选中任意支持的字幕文件按 **空格键** 即可预览。

## 从源码构建与本地安装

环境要求：macOS 14.0+ 与 Xcode（或 Command Line Tools）。

```bash
# 1. 运行解析器、全球编码识别与多语言单元测试
./scripts/test-parser.sh

# 2. 构建 Universal (arm64 + x86_64) 应用包并安装到 ~/Applications，自动完成注册
./scripts/install-local.sh
```

安装完成后，可在 Finder 中打开本仓库的 `Examples/` 目录（含 `bilingual-demo.srt`、`fansub-demo.ass`、`korean-demo.smi`、`lyrics-demo.lrc`、`webvtt-demo.vtt`）按空格体验。

## 命令行管理与排障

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

## 一个有趣的冷知识：第一位用户居然是 macOS

在从零复测这款插件时，我们遇到了一个哭笑不得的现象：明明已经在「系统设置 → 快速查看」里把 `SRTQuickLook` 的权限**关掉**了，再对着 `.srt` 或 `.ass` 按下空格——原本“按了个寂寞”、只显示大文件图标的 macOS，居然自己认出字幕并直接预览出来了！

原因其实很妙：macOS 默认并不认识 `.srt`、`.ass`、`.lrc` 等后缀，只能把它们标记为未知动态类型（`dyn.*`）；而 `SRTQuickLook` 在放入应用程序目录注册时，顺手通过 UTI 声明“教会”了 macOS：**这些字幕文件本质上都属于纯文本（`public.plain-text`）**。于是哪怕关掉扩展开关，macOS 也学会了直接调用自带的纯文本预览器来打开它们。

好家伙，第一位用户居然是 macOS 自己，而且还是“学完手艺就能把老师晾在一边”的那种：

- 如果你只需要看最原始的 UTF-8 字幕源码：装上 `SRTQuickLook` 再把扩展关掉，macOS 自己就会预览了（注：若彻底删除 `SRTQuickLook.app` 并清空废纸篓，待系统刷新注册表后 macOS 还是会“忘掉”这件事）；
- 如果你不想面对 `.ass` 开头上百行的样式表与满屏 `{\fad\pos}` 特效码、需要 `GB18030` / `Big5` / `Shift-JIS` 等老字幕防乱码、需要双语主副行区分以及 `⌘C` 复制自动去时间轴——那还是让 `SRTQuickLook` 继续干活吧，争取早日等到苹果原生内置它的那天。

## License

[GPL-3.0](LICENSE)
