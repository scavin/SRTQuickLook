import Foundation

public enum SubtitleParser {
    public static func parse(
        loadedFile: SubtitleLoadedFile,
        fileExtension: String
    ) -> ParsedSubtitleDocument {
        var format = SubtitleFormat(fileExtension: fileExtension, sampleContent: loadedFile.text)
        if format == .unknown {
            format = SubtitleFormat.sniff(loadedFile.text)
        }

        let result: (cues: [SubtitleCue], metadata: [SubtitleMetadataItem])
        switch format {
        case .srt:
            result = (parseSRT(loadedFile.text), [])
        case .vtt:
            result = parseVTT(loadedFile.text)
        case .ass, .ssa:
            result = parseASS(loadedFile.text)
        case .lrc:
            result = parseLRC(loadedFile.text)
        case .sub:
            result = parseSUB(loadedFile.text)
        case .sbv:
            result = (parseSBV(loadedFile.text), [])
        case .smi:
            result = parseSMI(loadedFile.text)
        case .unknown:
            // Fallback attempt: try SRT, then LRC, then plain line cues
            let srtAttempt = parseSRT(loadedFile.text)
            if !srtAttempt.isEmpty {
                format = .srt
                result = (srtAttempt, [])
            } else {
                result = ([], [])
            }
        }

        return ParsedSubtitleDocument(
            format: format,
            cues: result.cues,
            metadata: result.metadata,
            rawText: loadedFile.text,
            encoding: loadedFile.encoding,
            fileSizeBytes: loadedFile.fileSizeBytes,
            wasTruncated: loadedFile.wasTruncated
        )
    }

    // MARK: - SubRip (.srt)

    public static func parseSRT(_ text: String) -> [SubtitleCue] {
        let lines = text.components(separatedBy: "\n")
        var cues: [SubtitleCue] = []
        var i = 0
        let total = lines.count

        while i < total {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                i += 1
                continue
            }

            var explicitSeq: Int?
            var timingLineIndex = i

            if let seq = Int(trimmed), i + 1 < total, lines[i + 1].contains("-->") {
                explicitSeq = seq
                timingLineIndex = i + 1
            } else if trimmed.contains("-->") {
                timingLineIndex = i
            } else {
                i += 1
                continue
            }

            guard let (startMs, endMs) = parseArrowTimingLine(lines[timingLineIndex]) else {
                i += 1
                continue
            }

            i = timingLineIndex + 1
            var bodyLines: [String] = []
            while i < total {
                let current = lines[i]
                if current.trimmingCharacters(in: .whitespaces).isEmpty {
                    break
                }
                // Guard against malformed SRT files missing blank lines between blocks
                if let _ = Int(current.trimmingCharacters(in: .whitespaces)),
                   i + 1 < total,
                   lines[i + 1].contains("-->") {
                    break
                }
                bodyLines.append(current)
                i += 1
            }

            let cleanedLines = cleanCueLines(bodyLines)
            guard !cleanedLines.isEmpty else { continue }

            let cueNumber = explicitSeq ?? (cues.count + 1)
            cues.append(
                SubtitleCue(
                    id: cues.count + 1,
                    index: cueNumber,
                    startTimeMs: startMs,
                    endTimeMs: endMs,
                    startTimeText: SubtitleTimestampFormatter.formatFullTimestamp(startMs),
                    endTimeText: SubtitleTimestampFormatter.formatFullTimestamp(endMs),
                    lines: cleanedLines
                )
            )
        }

        return cues
    }

    // MARK: - WebVTT (.vtt)

    public static func parseVTT(_ text: String) -> (cues: [SubtitleCue], metadata: [SubtitleMetadataItem]) {
        let lines = text.components(separatedBy: "\n")
        var cues: [SubtitleCue] = []
        var metadata: [SubtitleMetadataItem] = []
        var i = 0
        let total = lines.count

        // Skip WEBVTT header and extract optional header description
        if i < total {
            let first = lines[i].trimmingCharacters(in: .whitespaces)
            if first.hasPrefix("WEBVTT") {
                let headerRest = first.dropFirst("WEBVTT".count)
                    .trimmingCharacters(in: CharacterSet(charactersIn: " \t-—:"))
                if !headerRest.isEmpty {
                    metadata.append(SubtitleMetadataItem(key: "Title", value: headerRest))
                }
                i += 1
                // Header metadata lines before first blank line (e.g. Kind: captions, Language: en)
                while i < total {
                    let metaLine = lines[i].trimmingCharacters(in: .whitespaces)
                    if metaLine.isEmpty || metaLine.contains("-->") { break }
                    if let colon = metaLine.firstIndex(of: ":") {
                        let k = metaLine[..<colon].trimmingCharacters(in: .whitespaces)
                        let v = metaLine[metaLine.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                        if !k.isEmpty, !v.isEmpty {
                            metadata.append(SubtitleMetadataItem(key: k, value: v))
                        }
                    }
                    i += 1
                }
            }
        }

        while i < total {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                i += 1
                continue
            }

            // Skip STYLE, NOTE, and REGION blocks
            if trimmed == "STYLE" || trimmed.hasPrefix("STYLE ")
                || trimmed == "NOTE" || trimmed.hasPrefix("NOTE ")
                || trimmed == "REGION" || trimmed.hasPrefix("REGION ") {
                i += 1
                while i < total && !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
                    i += 1
                }
                continue
            }

            var timingIndex = i
            if !trimmed.contains("-->") {
                if i + 1 < total, lines[i + 1].contains("-->") {
                    timingIndex = i + 1
                } else {
                    i += 1
                    continue
                }
            }

            guard let (startMs, endMs) = parseArrowTimingLine(lines[timingIndex]) else {
                i += 1
                continue
            }

            i = timingIndex + 1
            var rawBody: [String] = []
            while i < total && !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
                rawBody.append(lines[i])
                i += 1
            }

            let (speaker, cleanedLines) = cleanVTTCueLines(rawBody)
            guard !cleanedLines.isEmpty else { continue }

            let nextIndex = cues.count + 1
            cues.append(
                SubtitleCue(
                    id: nextIndex,
                    index: nextIndex,
                    startTimeMs: startMs,
                    endTimeMs: endMs,
                    startTimeText: SubtitleTimestampFormatter.formatFullTimestamp(startMs),
                    endTimeText: SubtitleTimestampFormatter.formatFullTimestamp(endMs),
                    speakerOrStyle: speaker,
                    lines: cleanedLines
                )
            )
        }

        return (cues, metadata)
    }

    // MARK: - SubStation Alpha (.ass / .ssa)

    public static func parseASS(_ text: String) -> (cues: [SubtitleCue], metadata: [SubtitleMetadataItem]) {
        let lines = text.components(separatedBy: "\n")
        var metadata: [SubtitleMetadataItem] = []
        var section = ""
        var formatFields: [String] = [
            "layer", "start", "end", "style", "name", "marginl", "marginr", "marginv", "effect", "text",
        ]

        struct RawASSDialogue {
            let startMs: Int
            let endMs: Int
            let speakerOrStyle: String?
            let lines: [String]
        }

        var rawDialogues: [RawASSDialogue] = []
        var seenLayerDuplicates = Set<String>()

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix(";") {
                continue
            }
            if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                section = trimmed.lowercased()
                continue
            }

            if section == "[script info]" {
                if let colon = trimmed.firstIndex(of: ":") {
                    let key = trimmed[..<colon].trimmingCharacters(in: .whitespaces)
                    let value = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                    let wantedKeys: Set<String> = ["title", "original script", "original translation"]
                    if wantedKeys.contains(key.lowercased()),
                       !value.isEmpty,
                       value.lowercased() != "<untitled>" {
                        metadata.append(SubtitleMetadataItem(key: key, value: value))
                    }
                }
                continue
            }

            guard section == "[events]" else { continue }

            if trimmed.lowercased().hasPrefix("format:") {
                let spec = trimmed.dropFirst("format:".count)
                let parsedFields = spec.split(separator: ",").map {
                    $0.trimmingCharacters(in: .whitespaces).lowercased()
                }
                if parsedFields.count >= 4 {
                    formatFields = parsedFields
                }
                continue
            }

            guard trimmed.lowercased().hasPrefix("dialogue:") else { continue }
            let payload = String(trimmed.dropFirst("dialogue:".count)).trimmingCharacters(in: .whitespaces)
            let columns = splitCSVWithRemainder(payload, maxSplits: max(1, formatFields.count - 1))
            guard columns.count == formatFields.count else { continue }

            var fieldMap: [String: String] = [:]
            for (idx, name) in formatFields.enumerated() {
                fieldMap[name] = columns[idx]
            }

            guard let startStr = fieldMap["start"],
                  let endStr = fieldMap["end"],
                  let rawTextField = fieldMap["text"],
                  let startMs = parseFlexibleTimestamp(startStr),
                  let endMs = parseFlexibleTimestamp(endStr)
            else { continue }

            // Skip ASS vector drawing commands ({\p1}...{\p0}) used by fansub logos/karaoke shapes
            if isASSVectorDrawing(rawTextField) {
                continue
            }

            let cleanedLines = cleanASSText(rawTextField)
            guard !cleanedLines.isEmpty else { continue }

            let joinedText = cleanedLines.joined(separator: "\n")
            let dedupKey = "\(startMs)|\(endMs)|\(joinedText)"
            guard seenLayerDuplicates.insert(dedupKey).inserted else { continue }

            let actorName = fieldMap["name"]?.trimmingCharacters(in: .whitespaces) ?? ""
            let styleName = fieldMap["style"]?.trimmingCharacters(in: .whitespaces) ?? ""
            let ignoredStyles: Set<String> = ["default", "*default", "main", "normal", ""]
            let label: String?
            if !actorName.isEmpty, actorName.lowercased() != "ntp" {
                label = actorName
            } else if !ignoredStyles.contains(styleName.lowercased()) {
                label = styleName
            } else {
                label = nil
            }

            rawDialogues.append(
                RawASSDialogue(
                    startMs: startMs,
                    endMs: endMs,
                    speakerOrStyle: label,
                    lines: cleanedLines
                )
            )
        }

        // Merge consecutive simultaneous bilingual cues (common in ASS where CHN and ENG are separate Dialogue lines with identical timestamps)
        var mergedDialogues: [RawASSDialogue] = []
        for item in rawDialogues {
            if let last = mergedDialogues.last,
               last.startMs == item.startMs,
               last.endMs == item.endMs,
               last.lines != item.lines,
               last.lines.count + item.lines.count <= 3 {
                var combinedLines = last.lines
                for l in item.lines where !combinedLines.contains(l) {
                    combinedLines.append(l)
                }
                mergedDialogues[mergedDialogues.count - 1] = RawASSDialogue(
                    startMs: last.startMs,
                    endMs: last.endMs,
                    speakerOrStyle: last.speakerOrStyle ?? item.speakerOrStyle,
                    lines: combinedLines
                )
            } else {
                mergedDialogues.append(item)
            }
        }

        let cues = mergedDialogues.enumerated().map { index, item in
            SubtitleCue(
                id: index + 1,
                index: index + 1,
                startTimeMs: item.startMs,
                endTimeMs: item.endMs,
                startTimeText: SubtitleTimestampFormatter.formatFullTimestamp(item.startMs),
                endTimeText: SubtitleTimestampFormatter.formatFullTimestamp(item.endMs),
                speakerOrStyle: item.speakerOrStyle,
                lines: item.lines
            )
        }

        return (cues, metadata)
    }

    // MARK: - LRC Lyrics (.lrc)

    public static func parseLRC(_ text: String) -> (cues: [SubtitleCue], metadata: [SubtitleMetadataItem]) {
        let lines = text.components(separatedBy: "\n")
        var metadata: [SubtitleMetadataItem] = []
        var offsetMs = 0

        struct TimedLyric {
            let startMs: Int
            let order: Int
            let line: String
        }

        var rawLyrics: [TimedLyric] = []
        let tagRegex = try? NSRegularExpression(pattern: #"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]"#)
        let metaRegex = try? NSRegularExpression(pattern: #"^\[([a-zA-Z]+):(.*)\]$"#)

        for (lineOrder, rawLine) in lines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            let nsLine = trimmed as NSString
            let matches = tagRegex?.matches(in: trimmed, range: NSRange(location: 0, length: nsLine.length)) ?? []

            if matches.isEmpty {
                if let metaMatch = metaRegex?.firstMatch(in: trimmed, range: NSRange(location: 0, length: nsLine.length)) {
                    let key = nsLine.substring(with: metaMatch.range(at: 1)).lowercased()
                    let val = nsLine.substring(with: metaMatch.range(at: 2)).trimmingCharacters(in: .whitespaces)
                    guard !val.isEmpty else { continue }
                    switch key {
                    case "ti": metadata.append(SubtitleMetadataItem(key: "Title", value: val))
                    case "ar": metadata.append(SubtitleMetadataItem(key: "Artist", value: val))
                    case "al": metadata.append(SubtitleMetadataItem(key: "Album", value: val))
                    case "by": metadata.append(SubtitleMetadataItem(key: "Creator", value: val))
                    case "offset": offsetMs = Int(val) ?? 0
                    default: break
                    }
                }
                continue
            }

            guard let lastMatch = matches.last else { continue }
            let lyricStartIndex = lastMatch.range.location + lastMatch.range.length
            var lyricBody = nsLine.substring(from: lyricStartIndex)
            // Strip inline word-level LRC timestamps like <00:12.34>
            lyricBody = lyricBody.replacingOccurrences(
                of: #"<\d{1,3}:\d{2}(?:[.:]\d{1,3})?>"#,
                with: "",
                options: .regularExpression
            )
            let cleanedLyric = cleanSingleLineMarkup(lyricBody)
            guard !cleanedLyric.isEmpty else { continue }

            for match in matches {
                let mins = Int(nsLine.substring(with: match.range(at: 1))) ?? 0
                let secs = Int(nsLine.substring(with: match.range(at: 2))) ?? 0
                var millis = 0
                if match.range(at: 3).location != NSNotFound {
                    let frac = nsLine.substring(with: match.range(at: 3))
                    millis = parseFractionalSeconds(frac)
                }
                let totalMs = max(0, mins * 60_000 + secs * 1_000 + millis + offsetMs)
                rawLyrics.append(TimedLyric(startMs: totalMs, order: lineOrder, line: cleanedLyric))
            }
        }

        rawLyrics.sort {
            if $0.startMs != $1.startMs { return $0.startMs < $1.startMs }
            return $0.order < $1.order
        }

        // Group bilingual LRC lines that share the exact same timestamp (very common in NetEase / QQ Music bilingual LRC!)
        var grouped: [(startMs: Int, lines: [String])] = []
        for item in rawLyrics {
            if let last = grouped.last, last.startMs == item.startMs {
                if !last.lines.contains(item.line) {
                    grouped[grouped.count - 1].lines.append(item.line)
                }
            } else {
                grouped.append((item.startMs, [item.line]))
            }
        }

        let cues = grouped.enumerated().map { idx, entry in
            SubtitleCue(
                id: idx + 1,
                index: idx + 1,
                startTimeMs: entry.startMs,
                endTimeMs: idx + 1 < grouped.count ? grouped[idx + 1].startMs : nil,
                startTimeText: SubtitleTimestampFormatter.formatMilliseconds(entry.startMs),
                endTimeText: "",
                lines: entry.lines
            )
        }

        return (cues, metadata)
    }

    // MARK: - MicroDVD / SubViewer (.sub)

    public static func parseSUB(_ text: String) -> (cues: [SubtitleCue], metadata: [SubtitleMetadataItem]) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.range(of: #"(?m)^\{\d+\}\{\d+\}"#, options: .regularExpression) != nil {
            return parseMicroDVD(text)
        } else {
            return (parseSBV(text), [])
        }
    }

    private static func parseMicroDVD(_ text: String) -> (cues: [SubtitleCue], metadata: [SubtitleMetadataItem]) {
        let lines = text.components(separatedBy: "\n")
        let regex = try? NSRegularExpression(pattern: #"^\{(\d+)\}\{(\d+)\}(.*)$"#)
        var fps = 23.976
        var metadata: [SubtitleMetadataItem] = []
        var cues: [SubtitleCue] = []

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let nsLine = trimmed as NSString
            guard let match = regex?.firstMatch(in: trimmed, range: NSRange(location: 0, length: nsLine.length)),
                  let startFrame = Int(nsLine.substring(with: match.range(at: 1))),
                  let endFrame = Int(nsLine.substring(with: match.range(at: 2)))
            else { continue }

            let payload = nsLine.substring(with: match.range(at: 3)).trimmingCharacters(in: .whitespaces)

            // MicroDVD convention: first cue {1}{1}23.976 or {0}{0}25.000 declares FPS
            if cues.isEmpty, startFrame <= 1, endFrame <= 1,
               let detectedFPS = Double(payload.replacingOccurrences(of: ",", with: ".")),
               (10.0...120.0).contains(detectedFPS) {
                fps = detectedFPS
                metadata.append(SubtitleMetadataItem(key: "FPS", value: String(format: "%.3f", fps)))
                continue
            }

            let cleanedParts = payload
                .components(separatedBy: "|")
                .map { part -> String in
                    let stripped = part.replacingOccurrences(
                        of: #"\{[^}]*\}"#,
                        with: "",
                        options: .regularExpression
                    )
                    return cleanSingleLineMarkup(stripped)
                }
                .filter { !$0.isEmpty }

            guard !cleanedParts.isEmpty else { continue }

            let startMs = Int((Double(startFrame) / fps) * 1000.0)
            let endMs = Int((Double(endFrame) / fps) * 1000.0)
            let nextIndex = cues.count + 1
            cues.append(
                SubtitleCue(
                    id: nextIndex,
                    index: nextIndex,
                    startTimeMs: startMs,
                    endTimeMs: endMs,
                    startTimeText: SubtitleTimestampFormatter.formatFullTimestamp(startMs),
                    endTimeText: SubtitleTimestampFormatter.formatFullTimestamp(endMs),
                    lines: cleanedParts
                )
            )
        }

        return (cues, metadata)
    }

    // MARK: - SubViewer / YouTube SBV (.sbv)

    public static func parseSBV(_ text: String) -> [SubtitleCue] {
        let lines = text.components(separatedBy: "\n")
        var cues: [SubtitleCue] = []
        var i = 0
        let total = lines.count

        while i < total {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("[") {
                i += 1
                continue
            }

            let parts = trimmed.split(separator: ",", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            guard parts.count == 2,
                  let startMs = parseFlexibleTimestamp(parts[0]),
                  let endMs = parseFlexibleTimestamp(parts[1])
            else {
                i += 1
                continue
            }

            i += 1
            var rawBody: [String] = []
            while i < total && !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
                // Support SubViewer 2.0 [br] inline line breaks
                let expanded = lines[i]
                    .replacingOccurrences(of: "[br]", with: "\n", options: .caseInsensitive)
                    .components(separatedBy: "\n")
                rawBody.append(contentsOf: expanded)
                i += 1
            }

            let cleanedLines = cleanCueLines(rawBody)
            guard !cleanedLines.isEmpty else { continue }

            let nextIndex = cues.count + 1
            cues.append(
                SubtitleCue(
                    id: nextIndex,
                    index: nextIndex,
                    startTimeMs: startMs,
                    endTimeMs: endMs,
                    startTimeText: SubtitleTimestampFormatter.formatFullTimestamp(startMs),
                    endTimeText: SubtitleTimestampFormatter.formatFullTimestamp(endMs),
                    lines: cleanedLines
                )
            )
        }

        return cues
    }

    // MARK: - SAMI (.smi / .sami)

    public static func parseSMI(_ text: String) -> (cues: [SubtitleCue], metadata: [SubtitleMetadataItem]) {
        var metadata: [SubtitleMetadataItem] = []

        // Extract optional <TITLE>...</TITLE>
        if let titleRegex = try? NSRegularExpression(pattern: #"<title[^>]*>(.*?)</title>"#, options: [.caseInsensitive, .dotMatchesLineSeparators]),
           let match = titleRegex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) {
            let rawTitle = (text as NSString).substring(with: match.range(at: 1))
            let cleanedTitle = cleanSingleLineMarkup(rawTitle)
            if !cleanedTitle.isEmpty {
                metadata.append(SubtitleMetadataItem(key: "Title", value: cleanedTitle))
            }
        }

        // Remove HTML comments, <HEAD>...</HEAD>, and <STYLE>...</STYLE>
        var body = text.replacingOccurrences(of: #"<!--[\s\S]*?-->"#, with: "", options: .regularExpression)
        body = body.replacingOccurrences(of: #"(?is)<head\b[^>]*>.*?</head>"#, with: "", options: .regularExpression)
        body = body.replacingOccurrences(of: #"(?is)<style\b[^>]*>.*?</style>"#, with: "", options: .regularExpression)

        let nsBody = body as NSString
        guard let syncRegex = try? NSRegularExpression(
            pattern: #"<sync\b[^>]*?\bstart\s*=\s*["']?(-?\d+)["']?[^>]*>"#,
            options: [.caseInsensitive]
        ) else {
            return ([], metadata)
        }

        let matches = syncRegex.matches(in: body, range: NSRange(location: 0, length: nsBody.length))
        guard !matches.isEmpty else { return ([], metadata) }

        struct RawSMISegment {
            let startMs: Int
            var endMs: Int?
            var lines: [String]
        }

        var segments: [RawSMISegment] = []

        for (i, match) in matches.enumerated() {
            let startMs = max(0, Int(nsBody.substring(with: match.range(at: 1))) ?? 0)
            let contentStart = match.range.location + match.range.length
            let contentEnd = (i + 1 < matches.count) ? matches[i + 1].range.location : nsBody.length
            guard contentEnd >= contentStart else { continue }

            var chunk = nsBody.substring(with: NSRange(location: contentStart, length: contentEnd - contentStart))
            // Convert <br>, <p>, </p> into newlines before stripping remaining HTML tags
            chunk = chunk.replacingOccurrences(of: #"(?i)<br\s*/?>"#, with: "\n", options: .regularExpression)
            chunk = chunk.replacingOccurrences(of: #"(?i)</?p\b[^>]*>"#, with: "\n", options: .regularExpression)

            let rawLines = chunk.components(separatedBy: "\n")
            let cleanedLines = rawLines
                .map { cleanSingleLineMarkup($0) }
                .filter { !$0.isEmpty }

            // In SAMI, <SYNC Start=xxxx><P>&nbsp; is an explicit clear-screen marker ending the previous cue
            if cleanedLines.isEmpty {
                if !segments.isEmpty, segments[segments.count - 1].endMs == nil {
                    segments[segments.count - 1].endMs = startMs
                }
                continue
            }

            // Merge consecutive bilingual <SYNC> blocks sharing the same timestamp
            if let last = segments.last, last.startMs == startMs {
                var merged = last.lines
                for line in cleanedLines where !merged.contains(line) {
                    merged.append(line)
                }
                segments[segments.count - 1].lines = merged
            } else {
                if !segments.isEmpty, segments[segments.count - 1].endMs == nil {
                    segments[segments.count - 1].endMs = startMs
                }
                segments.append(RawSMISegment(startMs: startMs, endMs: nil, lines: cleanedLines))
            }
        }

        let cues = segments.enumerated().map { idx, seg in
            let endMs = seg.endMs ?? (seg.startMs + 3_000)
            return SubtitleCue(
                id: idx + 1,
                index: idx + 1,
                startTimeMs: seg.startMs,
                endTimeMs: endMs,
                startTimeText: SubtitleTimestampFormatter.formatFullTimestamp(seg.startMs),
                endTimeText: SubtitleTimestampFormatter.formatFullTimestamp(endMs),
                lines: seg.lines
            )
        }

        return (cues, metadata)
    }

    // MARK: - Helpers

    private static func parseArrowTimingLine(_ line: String) -> (Int, Int)? {
        let parts = line.components(separatedBy: "-->")
        guard parts.count == 2 else { return nil }
        let rawStart = parts[0].trimmingCharacters(in: .whitespaces)
        // Strip trailing WebVTT cue settings or SRT coordinates after whitespace
        let rawEndTokens = parts[1].trimmingCharacters(in: .whitespaces)
            .split(whereSeparator: { $0.isWhitespace })
        guard let rawEnd = rawEndTokens.first,
              let startMs = parseFlexibleTimestamp(rawStart),
              let endMs = parseFlexibleTimestamp(String(rawEnd))
        else { return nil }
        return (startMs, endMs)
    }

    static func parseFlexibleTimestamp(_ raw: String) -> Int? {
        let cleaned = raw.trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty else { return nil }

        let normalized = cleaned.replacingOccurrences(of: ",", with: ".")
        let dotParts = normalized.split(separator: ".", maxSplits: 1)
        let hmsPart = String(dotParts[0])
        let millis = dotParts.count == 2 ? parseFractionalSeconds(String(dotParts[1])) : 0

        let segments = hmsPart.split(separator: ":")
        switch segments.count {
        case 3:
            guard let h = Int(segments[0]),
                  let m = Int(segments[1]),
                  let s = Int(segments[2]) else { return nil }
            return h * 3_600_000 + m * 60_000 + s * 1_000 + millis
        case 2:
            guard let m = Int(segments[0]),
                  let s = Int(segments[1]) else { return nil }
            return m * 60_000 + s * 1_000 + millis
        default:
            return nil
        }
    }

    private static func parseFractionalSeconds(_ frac: String) -> Int {
        let digits = String(frac.prefix(3).filter(\.isNumber))
        guard let value = Int(digits) else { return 0 }
        switch digits.count {
        case 1: return value * 100
        case 2: return value * 10
        default: return value
        }
    }

    private static func splitCSVWithRemainder(_ text: String, maxSplits: Int) -> [String] {
        var results: [String] = []
        var currentStart = text.startIndex
        var splits = 0

        var idx = text.startIndex
        while idx < text.endIndex && splits < maxSplits {
            if text[idx] == "," {
                results.append(String(text[currentStart..<idx]))
                currentStart = text.index(after: idx)
                splits += 1
            }
            idx = text.index(after: idx)
        }
        results.append(String(text[currentStart...]))
        return results
    }

    private static func isASSVectorDrawing(_ rawText: String) -> Bool {
        // Matches {\...\p1...} through {\...\p9...} where \p0 doesn't immediately reset before content
        guard rawText.contains("\\p") else { return false }
        if rawText.range(of: #"\{[^}]*\\p[1-9]\d*(?:[^0-9][^}]*)?\}"#, options: .regularExpression) != nil {
            let stripped = rawText.replacingOccurrences(of: #"\{[^}]*\}"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            // Vector paths consist strictly of drawing commands (m, n, l, b, s, p, c) and numbers
            if stripped.range(of: #"^[mnlbspcMNLBSPC0-9.\-\s]+$"#, options: .regularExpression) != nil {
                return true
            }
        }
        return false
    }

    private static func cleanASSText(_ rawText: String) -> [String] {
        let withNewlines = rawText
            .replacingOccurrences(of: "\\N", with: "\n")
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\h", with: " ")
        let withoutOverrides = withNewlines.replacingOccurrences(
            of: #"\{[^}]*\}"#,
            with: "",
            options: .regularExpression
        )
        return cleanCueLines(withoutOverrides.components(separatedBy: "\n"))
    }

    private static func cleanVTTCueLines(_ rawLines: [String]) -> (speaker: String?, lines: [String]) {
        var speaker: String?
        var cleaned: [String] = []

        let voiceRegex = try? NSRegularExpression(pattern: #"^<v(?:\.[^>\s]+)*\s+([^>]+)>"#)

        for line in rawLines {
            var working = line.trimmingCharacters(in: .whitespaces)
            if speaker == nil,
               let match = voiceRegex?.firstMatch(
                   in: working,
                   range: NSRange(location: 0, length: (working as NSString).length)
               ) {
                speaker = (working as NSString).substring(with: match.range(at: 1))
                    .trimmingCharacters(in: .whitespaces)
            }
            working = cleanSingleLineMarkup(working)
            if !working.isEmpty {
                cleaned.append(working)
            }
        }

        return (speaker, cleaned)
    }

    private static func cleanCueLines(_ rawLines: [String]) -> [String] {
        rawLines
            .map(cleanSingleLineMarkup)
            .filter { !$0.isEmpty }
    }

    private static func cleanSingleLineMarkup(_ raw: String) -> String {
        var s = raw
        // Strip ASS inline override blocks inside SRT/VTT (e.g. {\an8})
        s = s.replacingOccurrences(of: #"\{[^}]*\}"#, with: "", options: .regularExpression)
        // Strip HTML / WebVTT tags (<i>, </b>, <font color="...">, <c.yellow>, <00:01:02.000>)
        s = s.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        // Decode basic HTML entities
        if s.contains("&") {
            s = s
                .replacingOccurrences(of: "&nbsp;", with: " ")
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&#39;", with: "'")
                .replacingOccurrences(of: "&apos;", with: "'")
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
