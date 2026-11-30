import Foundation

public enum SubtitleFormat: String, CaseIterable, Sendable, Identifiable {
    case srt
    case vtt
    case ass
    case ssa
    case lrc
    case sub
    case sbv
    case smi
    case unknown

    public var id: String { rawValue }

    public init(fileExtension: String, sampleContent: String? = nil) {
        switch fileExtension.lowercased() {
        case "srt":
            self = .srt
        case "vtt", "webvtt":
            self = .vtt
        case "ass":
            self = .ass
        case "ssa":
            self = .ssa
        case "lrc":
            self = .lrc
        case "sub":
            self = .sub
        case "sbv":
            self = .sbv
        case "smi", "sami":
            self = .smi
        default:
            if let sample = sampleContent {
                self = Self.sniff(sample)
            } else {
                self = .unknown
            }
        }
    }

    public static func sniff(_ content: String) -> SubtitleFormat {
        let head = String(content.prefix(2048)).trimmingCharacters(in: .whitespacesAndNewlines)
        if head.hasPrefix("WEBVTT") {
            return .vtt
        }
        if head.range(of: #"<sami\b|<sync\s+start\s*="#, options: [.regularExpression, .caseInsensitive]) != nil {
            return .smi
        }
        if head.contains("[Script Info]") || head.contains("[V4+ Styles]") || head.contains("\nDialogue:") {
            return head.contains("V4.00+") ? .ass : .ssa
        }
        if head.range(of: #"(?m)^\[\d{1,3}:\d{2}(?:[.:]\d{1,3})?\]"#, options: .regularExpression) != nil {
            return .lrc
        }
        if head.range(of: #"(?m)^\{\d+\}\{\d+\}"#, options: .regularExpression) != nil {
            return .sub
        }
        if head.range(of: #"(?m)^\d{1,2}:\d{2}:\d{2}[.,]\d{2,3}\s*-->\s*\d{1,2}:\d{2}:\d{2}[.,]\d{2,3}"#, options: .regularExpression) != nil {
            return .srt
        }
        if head.range(of: #"(?m)^\d{1,2}:\d{2}:\d{2}\.\d{2,3},\d{1,2}:\d{2}:\d{2}\.\d{2,3}$"#, options: .regularExpression) != nil {
            return .sbv
        }
        return .unknown
    }

    public var badgeTitle: String {
        switch self {
        case .srt: "SRT"
        case .vtt: "WebVTT"
        case .ass: "ASS"
        case .ssa: "SSA"
        case .lrc: "LRC"
        case .sub: "SUB"
        case .sbv: "SBV"
        case .smi: "SAMI"
        case .unknown: "SUBTITLE"
        }
    }

    public var fullDisplayName: String {
        switch self {
        case .srt: "SubRip Subtitle"
        case .vtt: "WebVTT Subtitle"
        case .ass: "Advanced SubStation Alpha"
        case .ssa: "SubStation Alpha"
        case .lrc: "Synchronized Lyrics"
        case .sub: "MicroDVD / SubViewer"
        case .sbv: "YouTube SubViewer"
        case .smi: "SAMI Subtitle"
        case .unknown: "Subtitle Text"
        }
    }

    public var showsEndTime: Bool {
        switch self {
        case .lrc:
            false
        default:
            true
        }
    }
}

public struct SubtitleCue: Identifiable, Equatable, Sendable {
    public let id: Int
    public let index: Int
    public let startTimeMs: Int?
    public let endTimeMs: Int?
    public let startTimeText: String
    public let endTimeText: String
    public let speakerOrStyle: String?
    public let lines: [String]

    public init(
        id: Int,
        index: Int,
        startTimeMs: Int?,
        endTimeMs: Int?,
        startTimeText: String,
        endTimeText: String = "",
        speakerOrStyle: String? = nil,
        lines: [String]
    ) {
        self.id = id
        self.index = index
        self.startTimeMs = startTimeMs
        self.endTimeMs = endTimeMs
        self.startTimeText = startTimeText
        self.endTimeText = endTimeText
        self.speakerOrStyle = speakerOrStyle
        self.lines = lines
    }

    public var plainText: String {
        lines.joined(separator: "\n")
    }

    public var primaryLine: String {
        lines.first ?? ""
    }

    public var secondaryLines: [String] {
        guard lines.count > 1 else { return [] }
        return Array(lines.dropFirst())
    }

    public var isBilingualCandidate: Bool {
        lines.count >= 2
    }
}

public struct SubtitleMetadataItem: Equatable, Sendable, Identifiable {
    public var id: String { "\(key):\(value)" }
    public let key: String
    public let value: String

    public init(key: String, value: String) {
        self.key = key
        self.value = value
    }
}

public struct ParsedSubtitleDocument: Sendable {
    public let format: SubtitleFormat
    public let cues: [SubtitleCue]
    public let metadata: [SubtitleMetadataItem]
    public let rawText: String
    public let encoding: DetectedEncoding
    public let fileSizeBytes: Int
    public let wasTruncated: Bool

    public init(
        format: SubtitleFormat,
        cues: [SubtitleCue],
        metadata: [SubtitleMetadataItem],
        rawText: String,
        encoding: DetectedEncoding,
        fileSizeBytes: Int,
        wasTruncated: Bool
    ) {
        self.format = format
        self.cues = cues
        self.metadata = metadata
        self.rawText = rawText
        self.encoding = encoding
        self.fileSizeBytes = fileSizeBytes
        self.wasTruncated = wasTruncated
    }

    public var totalDurationText: String? {
        let maxMs = cues.compactMap { $0.endTimeMs ?? $0.startTimeMs }.max()
        guard let maxMs, maxMs > 0 else { return nil }
        return SubtitleTimestampFormatter.formatMilliseconds(maxMs, includeMilliseconds: false)
    }

    public var bilingualCueCount: Int {
        cues.filter(\.isBilingualCandidate).count
    }

    public var dialogueOnlyText: String {
        cues.map(\.plainText).joined(separator: "\n")
    }
}

public enum SubtitleTimestampFormatter {
    public static func formatMilliseconds(_ totalMs: Int, includeMilliseconds: Bool = true) -> String {
        let clamped = max(0, totalMs)
        let hours = clamped / 3_600_000
        let minutes = (clamped % 3_600_000) / 60_000
        let seconds = (clamped % 60_000) / 1_000
        let millis = clamped % 1_000

        if includeMilliseconds {
            if hours > 0 {
                return String(format: "%02d:%02d:%02d.%03d", hours, minutes, seconds, millis)
            } else {
                return String(format: "%02d:%02d.%03d", minutes, seconds, millis)
            }
        } else {
            if hours > 0 {
                return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
            } else {
                return String(format: "%02d:%02d", minutes, seconds)
            }
        }
    }

    public static func formatFullTimestamp(_ totalMs: Int) -> String {
        let clamped = max(0, totalMs)
        let hours = clamped / 3_600_000
        let minutes = (clamped % 3_600_000) / 60_000
        let seconds = (clamped % 60_000) / 1_000
        let millis = clamped % 1_000
        return String(format: "%02d:%02d:%02d.%03d", hours, minutes, seconds, millis)
    }
}
