import AppKit
import Foundation

extension NSAttributedString.Key {
    static let subtitleTimestamp = NSAttributedString.Key("com.scavin.srtquicklook.timestamp")
}

@MainActor
final class MinimalTimelinePreviewViewController: NSViewController {
    private static let dialogueIndent: CGFloat = 82
    private static let showsTimestampsKey = "showsTimestamps"

    // MARK: - State

    private var cachedData = Data()
    private var cachedFileSize = 0
    private var cachedTruncated = false
    private var fileExtension = ""
    private var document: ParsedSubtitleDocument?
    private var encodingOverride: DetectedEncoding?
    private var showsTimestamps: Bool = {
        if UserDefaults.standard.object(forKey: showsTimestampsKey) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: showsTimestampsKey)
    }()

    // MARK: - UI Elements

    private let scrollView = NSScrollView()
    private let textView = TimelineTextView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
    private let bottomDivider = NSBox()
    private let bottomBar = NSVisualEffectView()

    private let statusStack = NSStackView()
    private let leadingStatusLabel = NSTextField(labelWithString: "")
    private let durationDotLabel = NSTextField(labelWithString: "  ·  ")
    private let durationToggleButton = StatusDurationButton()
    private let trailingStatusLabel = NSTextField(labelWithString: "")

    private let encodingPopup = NSPopUpButton(frame: .zero, pullsDown: false)

    // MARK: - Lifecycle

    override func loadView() {
        view = NSView()
        setupHierarchy()
    }

    func load(loadedFile: SubtitleLoadedFile, url: URL) {
        cachedData = loadedFile.data
        cachedFileSize = loadedFile.fileSizeBytes
        cachedTruncated = loadedFile.wasTruncated
        fileExtension = url.pathExtension
        encodingOverride = nil

        let parsed = SubtitleParser.parse(loadedFile: loadedFile, fileExtension: fileExtension)
        document = parsed
        rebuildEncodingMenu(detected: parsed.encoding)
        renderDocument(resetScroll: true)
    }

    // MARK: - UI Setup

    private func setupHierarchy() {
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: 800, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.lineFragmentPadding = 0
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.drawsBackground = true
        textView.backgroundColor = .textBackgroundColor
        textView.textContainerInset = NSSize(width: 24, height: 18)

        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .textBackgroundColor
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        bottomDivider.boxType = .separator
        bottomDivider.translatesAutoresizingMaskIntoConstraints = false

        bottomBar.material = .headerView
        bottomBar.blendingMode = .withinWindow
        bottomBar.state = .followsWindowActiveState
        bottomBar.translatesAutoresizingMaskIntoConstraints = false

        for lbl in [leadingStatusLabel, durationDotLabel, trailingStatusLabel] {
            lbl.font = .systemFont(ofSize: 11)
            lbl.textColor = .secondaryLabelColor
        }
        leadingStatusLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        durationDotLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        durationToggleButton.setContentCompressionResistancePriority(.required, for: .horizontal)

        trailingStatusLabel.lineBreakMode = .byTruncatingTail
        trailingStatusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        durationToggleButton.target = self
        durationToggleButton.action = #selector(toggleTimestampsAction)

        statusStack.orientation = .horizontal
        statusStack.alignment = .centerY
        statusStack.spacing = 0
        statusStack.translatesAutoresizingMaskIntoConstraints = false
        statusStack.addArrangedSubview(leadingStatusLabel)
        statusStack.addArrangedSubview(durationDotLabel)
        statusStack.addArrangedSubview(durationToggleButton)
        statusStack.addArrangedSubview(trailingStatusLabel)

        encodingPopup.isBordered = false
        encodingPopup.controlSize = .small
        encodingPopup.font = .systemFont(ofSize: 11)
        encodingPopup.target = self
        encodingPopup.action = #selector(encodingPopupChanged(_:))
        encodingPopup.toolTip = SubtitleL10n.encodingTooltip
        encodingPopup.setContentHuggingPriority(.required, for: .horizontal)
        encodingPopup.setContentCompressionResistancePriority(.required, for: .horizontal)
        encodingPopup.translatesAutoresizingMaskIntoConstraints = false

        bottomBar.addSubview(statusStack)
        bottomBar.addSubview(encodingPopup)

        view.addSubview(scrollView)
        view.addSubview(bottomDivider)
        view.addSubview(bottomBar)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomDivider.topAnchor),

            bottomDivider.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomDivider.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomDivider.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),
            bottomDivider.heightAnchor.constraint(equalToConstant: 1),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            bottomBar.heightAnchor.constraint(equalToConstant: 25),

            statusStack.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 14),
            statusStack.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
            statusStack.trailingAnchor.constraint(lessThanOrEqualTo: encodingPopup.leadingAnchor, constant: -8),

            encodingPopup.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -8),
            encodingPopup.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
        ])
    }

    // MARK: - Rendering

    private func renderDocument(resetScroll: Bool) {
        guard let doc = document, let storage = textView.textStorage else { return }

        // Preserve relative scroll position when toggling timestamps in place
        let savedScrollFraction: CGFloat = {
            guard !resetScroll,
                  let docView = scrollView.documentView else { return 0 }
            let maxScroll = max(1, docView.bounds.height - scrollView.contentView.bounds.height)
            return scrollView.contentView.bounds.origin.y / maxScroll
        }()

        textView.showsCopyWithTimestampsMenuItem = showsTimestamps && !doc.cues.isEmpty

        if doc.cues.isEmpty {
            let fallbackAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: NSColor.labelColor,
            ]
            storage.setAttributedString(NSAttributedString(string: doc.rawText, attributes: fallbackAttrs))
        } else {
            storage.setAttributedString(buildTimelineAttributedString(for: doc, includeTimestamps: showsTimestamps))
        }

        if resetScroll {
            textView.scrollToBeginningOfDocument(nil)
        } else if let layoutManager = textView.layoutManager, let textContainer = textView.textContainer {
            layoutManager.ensureLayout(for: textContainer)
            let maxScroll = max(0, textView.bounds.height - scrollView.contentView.bounds.height)
            let targetY = min(maxScroll, max(0, savedScrollFraction * maxScroll))
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: targetY))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }

        updateStatusBar(for: doc)
    }

    private func buildTimelineAttributedString(
        for doc: ParsedSubtitleDocument,
        includeTimestamps: Bool
    ) -> NSAttributedString {
        let indent: CGFloat = includeTimestamps ? Self.dialogueIndent : 0
        let tabStops: [NSTextTab] = includeTimestamps ? [NSTextTab(textAlignment: .left, location: indent)] : []

        let singleLineParagraph = NSMutableParagraphStyle()
        singleLineParagraph.baseWritingDirection = .leftToRight
        singleLineParagraph.firstLineHeadIndent = 0
        singleLineParagraph.headIndent = indent
        singleLineParagraph.tabStops = tabStops
        singleLineParagraph.lineSpacing = 3
        singleLineParagraph.paragraphSpacing = 11

        let primaryWithSubParagraph = NSMutableParagraphStyle()
        primaryWithSubParagraph.baseWritingDirection = .leftToRight
        primaryWithSubParagraph.firstLineHeadIndent = 0
        primaryWithSubParagraph.headIndent = indent
        primaryWithSubParagraph.tabStops = tabStops
        primaryWithSubParagraph.lineSpacing = 3
        primaryWithSubParagraph.paragraphSpacing = 2.5

        let middleSecondaryParagraph = NSMutableParagraphStyle()
        middleSecondaryParagraph.baseWritingDirection = .leftToRight
        middleSecondaryParagraph.firstLineHeadIndent = indent
        middleSecondaryParagraph.headIndent = indent
        middleSecondaryParagraph.lineSpacing = 2
        middleSecondaryParagraph.paragraphSpacing = 2

        let lastSecondaryParagraph = NSMutableParagraphStyle()
        lastSecondaryParagraph.baseWritingDirection = .leftToRight
        lastSecondaryParagraph.firstLineHeadIndent = indent
        lastSecondaryParagraph.headIndent = indent
        lastSecondaryParagraph.lineSpacing = 2
        lastSecondaryParagraph.paragraphSpacing = 11

        let timestampFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        let speakerFont = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        let primaryFont = NSFont.systemFont(ofSize: 13.5, weight: .regular)
        let secondaryFont = NSFont.systemFont(ofSize: 12, weight: .regular)

        let timestampColor = NSColor.tertiaryLabelColor
        let speakerColor = NSColor.secondaryLabelColor
        let primaryColor = NSColor.labelColor
        let secondaryColor = NSColor.secondaryLabelColor

        let output = NSMutableAttributedString()
        let totalCues = doc.cues.count

        for (cueIndex, cue) in doc.cues.enumerated() {
            let isLastCue = (cueIndex == totalCues - 1)
            let hasSecondary = cue.lines.count >= 2
            let pStyle = hasSecondary ? primaryWithSubParagraph : singleLineParagraph

            if includeTimestamps {
                let timeText = compactTimestamp(for: cue, format: doc.format)
                output.append(
                    NSAttributedString(
                        string: timeText + "\t",
                        attributes: [
                            .font: timestampFont,
                            .foregroundColor: timestampColor,
                            .paragraphStyle: pStyle,
                            .subtitleTimestamp: true,
                        ]
                    )
                )
            }

            if let speaker = cue.speakerOrStyle, !speaker.isEmpty {
                output.append(
                    NSAttributedString(
                        string: "[\(speaker)] ",
                        attributes: [
                            .font: speakerFont,
                            .foregroundColor: speakerColor,
                            .paragraphStyle: pStyle,
                        ]
                    )
                )
            }

            let primarySuffix = (!hasSecondary && isLastCue) ? "" : "\n"
            output.append(
                NSAttributedString(
                    string: cue.primaryLine + primarySuffix,
                    attributes: [
                        .font: primaryFont,
                        .foregroundColor: primaryColor,
                        .paragraphStyle: pStyle,
                    ]
                )
            )

            if hasSecondary {
                let secLines = cue.secondaryLines
                for (secIdx, secLine) in secLines.enumerated() {
                    let isLastSec = (secIdx == secLines.count - 1)
                    let secStyle = isLastSec ? lastSecondaryParagraph : middleSecondaryParagraph
                    let suffix = (isLastCue && isLastSec) ? "" : "\n"
                    output.append(
                        NSAttributedString(
                            string: secLine + suffix,
                            attributes: [
                                .font: secondaryFont,
                                .foregroundColor: secondaryColor,
                                .paragraphStyle: secStyle,
                            ]
                        )
                    )
                }
            }
        }

        return output
    }

    private func compactTimestamp(for cue: SubtitleCue, format: SubtitleFormat) -> String {
        guard let ms = cue.startTimeMs else {
            return cue.startTimeText
        }
        let clamped = max(0, ms)
        if format == .lrc {
            let minutes = clamped / 60_000
            let seconds = (clamped % 60_000) / 1_000
            let centis = (clamped % 1_000) / 10
            return String(format: "%02d:%02d.%02d", minutes, seconds, centis)
        } else {
            let hours = clamped / 3_600_000
            let minutes = (clamped % 3_600_000) / 60_000
            let seconds = (clamped % 60_000) / 1_000
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        }
    }

    private func updateStatusBar(for doc: ParsedSubtitleDocument) {
        leadingStatusLabel.stringValue = "\(doc.format.badgeTitle)  ·  \(SubtitleL10n.cueCount(doc.cues.count))"

        if let duration = doc.totalDurationText {
            durationDotLabel.isHidden = false
            durationToggleButton.isHidden = false
            durationToggleButton.configure(
                text: SubtitleL10n.duration(duration),
                timestampsVisible: showsTimestamps
            )
            durationToggleButton.toolTip = SubtitleL10n.toggleTimestampsTooltip(currentlyVisible: showsTimestamps)
        } else {
            durationDotLabel.isHidden = true
            durationToggleButton.isHidden = true
        }

        var trailingParts: [String] = []
        if let titleMeta = doc.metadata.first(where: { $0.key.lowercased() == "title" })?.value {
            let artist = doc.metadata.first(where: { $0.key.lowercased() == "artist" })?.value
            if let artist, !artist.isEmpty {
                trailingParts.append("\(artist) - \(titleMeta)")
            } else {
                trailingParts.append(titleMeta)
            }
        }
        if doc.wasTruncated {
            trailingParts.append(SubtitleL10n.truncatedNotice)
        }

        if trailingParts.isEmpty {
            trailingStatusLabel.stringValue = ""
            trailingStatusLabel.isHidden = true
        } else {
            trailingStatusLabel.stringValue = "  ·  " + trailingParts.joined(separator: "  ·  ")
            trailingStatusLabel.isHidden = false
        }
    }

    // MARK: - Actions

    @objc private func toggleTimestampsAction() {
        showsTimestamps.toggle()
        UserDefaults.standard.set(showsTimestamps, forKey: Self.showsTimestampsKey)
        renderDocument(resetScroll: false)
    }

    // MARK: - Encoding Switcher

    private func rebuildEncodingMenu(detected: DetectedEncoding) {
        let menu = NSMenu()

        let autoTitle = encodingOverride == nil
            ? detected.shortLabel
            : SubtitleL10n.autoDetectEncoding(detected.shortLabel)
        let autoItem = NSMenuItem(
            title: autoTitle,
            action: #selector(selectAutoEncoding),
            keyEquivalent: ""
        )
        autoItem.target = self
        autoItem.state = encodingOverride == nil ? .on : .off
        menu.addItem(autoItem)
        menu.addItem(.separator())

        for enc in DetectedEncoding.manualChoices {
            let item = NSMenuItem(title: enc.rawValue, action: #selector(encodingPopupChanged(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = enc.rawValue
            item.state = encodingOverride == enc ? .on : .off
            menu.addItem(item)
        }

        encodingPopup.menu = menu
        if let override = encodingOverride {
            encodingPopup.selectItem(withTitle: override.rawValue)
        } else {
            encodingPopup.selectItem(at: 0)
        }
    }

    @objc private func selectAutoEncoding() {
        switchEncoding(to: nil)
    }

    @objc private func encodingPopupChanged(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let chosen = DetectedEncoding(rawValue: raw) else { return }
        switchEncoding(to: chosen)
    }

    private func switchEncoding(to newEncoding: DetectedEncoding?) {
        guard !cachedData.isEmpty else { return }
        encodingOverride = newEncoding

        let decoded: (text: String, encoding: DetectedEncoding)?
        if let newEncoding {
            if let str = SubtitleEncodingDetector.decode(cachedData, as: newEncoding) {
                decoded = (str, newEncoding)
            } else {
                NSSound.beep()
                if let current = document?.encoding {
                    rebuildEncodingMenu(detected: current)
                }
                return
            }
        } else {
            decoded = SubtitleEncodingDetector.detectAndDecode(cachedData)
        }

        guard let decoded else {
            NSSound.beep()
            return
        }

        let reloaded = SubtitleLoadedFile(
            data: cachedData,
            text: decoded.text,
            encoding: decoded.encoding,
            fileSizeBytes: cachedFileSize,
            wasTruncated: cachedTruncated
        )
        let parsed = SubtitleParser.parse(loadedFile: reloaded, fileExtension: fileExtension)
        document = parsed
        rebuildEncodingMenu(detected: parsed.encoding)
        renderDocument(resetScroll: false)
    }
}

// MARK: - Subtle Status-Bar Duration Button

private final class StatusDurationButton: NSButton {
    private var isHovering = false
    private var rawTitleText = ""
    private var timestampsVisible = true

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isBordered = false
        bezelStyle = .inline
        setButtonType(.momentaryChange)
        wantsLayer = true
        layer?.cornerRadius = 4
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        let base = super.intrinsicContentSize
        return NSSize(width: base.width + 8, height: 18)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        addTrackingArea(
            NSTrackingArea(
                rect: bounds,
                options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
        )
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        refreshAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        refreshAppearance()
    }

    func configure(text: String, timestampsVisible: Bool) {
        self.rawTitleText = text
        self.timestampsVisible = timestampsVisible
        refreshAppearance()
    }

    private func refreshAppearance() {
        layer?.backgroundColor = isHovering
            ? NSColor.labelColor.withAlphaComponent(0.08).cgColor
            : NSColor.clear.cgColor

        let color: NSColor = isHovering
            ? .labelColor
            : (timestampsVisible ? .secondaryLabelColor : .tertiaryLabelColor)

        var attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: color,
        ]
        if !timestampsVisible {
            attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            attrs[.strikethroughColor] = color
        }

        attributedTitle = NSAttributedString(string: rawTitleText, attributes: attrs)
        invalidateIntrinsicContentSize()
    }
}

// MARK: - TimelineTextView (Strips Timestamps Automatically on Copy)

private final class TimelineTextView: NSTextView {
    var showsCopyWithTimestampsMenuItem = true

    override func copy(_ sender: Any?) {
        let plainDialogue = selectedString(stripTimestamps: true)
        guard !plainDialogue.isEmpty else {
            super.copy(sender)
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(plainDialogue, forType: .string)
    }

    @objc private func copyWithTimestamps(_ sender: Any?) {
        let withTimestamps = selectedString(stripTimestamps: false)
        guard !withTimestamps.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(withTimestamps, forType: .string)
    }

    override var writablePasteboardTypes: [NSPasteboard.PasteboardType] {
        [.string]
    }

    override func writeSelection(to pboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        guard type == .string else {
            return super.writeSelection(to: pboard, type: type)
        }
        let plainDialogue = selectedString(stripTimestamps: true)
        guard !plainDialogue.isEmpty else { return false }
        pboard.clearContents()
        return pboard.setString(plainDialogue, forType: .string)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let baseMenu = super.menu(for: event) ?? NSMenu()
        if showsCopyWithTimestampsMenuItem && selectedRange().length > 0 {
            let copyTimedItem = NSMenuItem(
                title: SubtitleL10n.copyWithTimestamps,
                action: #selector(copyWithTimestamps(_:)),
                keyEquivalent: ""
            )
            copyTimedItem.target = self
            if let copyIndex = baseMenu.items.firstIndex(where: { $0.action == #selector(NSText.copy(_:)) }) {
                baseMenu.insertItem(copyTimedItem, at: copyIndex + 1)
            } else {
                baseMenu.insertItem(copyTimedItem, at: 0)
            }
        }
        return baseMenu
    }

    private func selectedString(stripTimestamps: Bool) -> String {
        guard let storage = textStorage else { return "" }
        let ranges = selectedRanges.map(\.rangeValue).filter { $0.length > 0 }
        guard !ranges.isEmpty else { return "" }

        var pieces: [String] = []
        for range in ranges {
            let sub = storage.attributedSubstring(from: range)
            if !stripTimestamps {
                pieces.append(sub.string.replacingOccurrences(of: "\t", with: "  "))
                continue
            }

            let mutable = NSMutableString()
            sub.enumerateAttribute(
                .subtitleTimestamp,
                in: NSRange(location: 0, length: sub.length),
                options: []
            ) { value, attrRange, _ in
                let isTimestamp = (value as? Bool) == true
                if !isTimestamp {
                    mutable.append((sub.string as NSString).substring(with: attrRange))
                }
            }
            pieces.append(String(mutable))
        }

        return pieces.joined(separator: "\n")
    }
}
