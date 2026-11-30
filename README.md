# SRTQuickLook

[English](README.md) · [简体中文](README.zh-CN.md)

A minimal, native **macOS Quick Look extension** for subtitle and lyric files (macOS 14+, pure Swift & AppKit, zero third-party dependencies).

Select any subtitle or lyric file in Finder and press **Space** to inspect clean dialogue and timestamps at a glance — without raw header clutter, override tags, or encoding mojibake.

## Features

- **8 Subtitle & Lyric Formats**: `.srt`, `.vtt`, `.ass`, `.ssa`, `.smi` / `.sami` (SAMI), `.lrc`, `.sub` (MicroDVD / SubViewer), and `.sbv`.
- **Distraction-Free Native Timeline**:
  - No noisy toolbars or spreadsheet headers — quiet monospaced timestamps on the left (`00:01:12`) and hanging-indented dialogue on the right.
  - Automatically strips `.ass` `[V4+ Styles]` headers, `{\pos\fad...}` override tags, multi-layer glow duplicates, and `\p1` vector drawing paths while merging simultaneous bilingual lines.
- **Natural Bilingual Hierarchy**: Multi-line / dual-language cues automatically style the primary line in standard label color (`13.5pt`) and secondary lines in subtle secondary label color (`12pt`).
- **Free Text Selection & Clean Copy**: Drag-select words or multiple paragraphs naturally; pressing `⌘C` **automatically strips timestamps** so you get pure dialogue text (or choose **Copy with Timestamps** from the context menu). Native macOS Look Up, system Translate popover, and `⌘F` find bar work out of the box.
- **Global Legacy Encoding Detection**: Automatically detects `UTF-8`, `UTF-16`, `UTF-32`, `GB18030` (Simplified Chinese), `Big5` (Traditional Chinese), `Shift-JIS` / `EUC-JP` (Japanese), `CP949 / EUC-KR` (Korean), `Windows-1251` (Cyrillic), `Windows-1250` (Central European), `Windows-1252` (Western), `Windows-1254` (Turkish), and `Windows-1256` (Arabic, with RTL layout safety), plus a discreet status-bar encoding switcher.
- **Localized Status Bar & Menus**: Automatically follows your macOS system language (English, Simplified/Traditional Chinese, Japanese, Korean, Spanish, Portuguese, Russian, Arabic, French, German, Turkish, Polish).
- **Zero Background Footprint & Player-Friendly UTIs**: Windowless `LSUIElement` container with no Dock icon, no background daemon, no network access, and `LSHandlerRank = None` so double-clicking still opens your preferred media player (compatible with IINA, VLC, Infuse, MacWhisper, mpv, and Aegisub UTIs).

## Installation

1. Download the latest `SRTQuickLook-v1.1.0-macOS-universal.zip` from [Releases](https://github.com/scavin/SRTQuickLook/releases) (Universal binary for Apple Silicon & Intel Macs, requires macOS 14.0+).
2. Extract and move `SRTQuickLook.app` into `/Applications`.
3. Because the binary is ad-hoc signed rather than notarized with a paid Apple Developer ID, run these two commands once in Terminal to clear quarantine and register the Quick Look extension silently:

```bash
xattr -cr /Applications/SRTQuickLook.app
open /Applications/SRTQuickLook.app
```

Then select any subtitle file in Finder and press **Space**.

## Build from Source

Requires macOS 14.0+ and Xcode (or Command Line Tools):

```bash
# 1. Run unit tests (format parsers, global encodings, localization)
./scripts/test-parser.sh

# 2. Build Universal app bundle and install to ~/Applications
./scripts/install-local.sh
```

Sample files are available in `Examples/` (`bilingual-demo.srt`, `fansub-demo.ass`, `korean-demo.smi`, `lyrics-demo.lrc`, `webvtt-demo.vtt`).

## CLI Management & Troubleshooting

```bash
~/Applications/SRTQuickLook.app/Contents/MacOS/SRTQuickLook status      # Check registration health
~/Applications/SRTQuickLook.app/Contents/MacOS/SRTQuickLook register    # Re-register & reset Quick Look cache
~/Applications/SRTQuickLook.app/Contents/MacOS/SRTQuickLook ensure      # Repair registration if needed
~/Applications/SRTQuickLook.app/Contents/MacOS/SRTQuickLook unregister  # Unregister extension
```

If Finder still caches an older previewer, verify **SRTQuickLook Preview** is enabled under **System Settings → General → Login Items & Extensions → Quick Look**, or run `killall Finder`.

Uninstall:

```bash
./scripts/uninstall-local.sh
```

## License

[GPL-3.0](LICENSE)
