import CoreFoundation
import Foundation

public enum DetectedEncoding: String, CaseIterable, Sendable, Identifiable {
    case utf8 = "UTF-8"
    case utf8BOM = "UTF-8 (BOM)"
    case utf16LE = "UTF-16 LE"
    case utf16BE = "UTF-16 BE"
    case utf32LE = "UTF-32 LE"
    case utf32BE = "UTF-32 BE"
    case gb18030 = "GB18030"
    case big5 = "Big5"
    case shiftJIS = "Shift-JIS"
    case eucJP = "EUC-JP"
    case eucKR = "EUC-KR"
    case windows1252 = "Windows-1252"
    case isoLatin1 = "ISO-8859-1"

    public var id: String { rawValue }

    public static let manualChoices: [DetectedEncoding] = [
        .utf8,
        .gb18030,
        .big5,
        .shiftJIS,
        .utf16LE,
        .utf16BE,
        .eucJP,
        .eucKR,
        .windows1252,
    ]

    public var stringEncoding: String.Encoding {
        switch self {
        case .utf8, .utf8BOM:
            return .utf8
        case .utf16LE:
            return .utf16LittleEndian
        case .utf16BE:
            return .utf16BigEndian
        case .utf32LE:
            return .utf32LittleEndian
        case .utf32BE:
            return .utf32BigEndian
        case .gb18030:
            return Self.cfEncoding(CFStringEncodings.GB_18030_2000)
        case .big5:
            return Self.cfEncoding(CFStringEncodings.big5_HKSCS_1999)
        case .shiftJIS:
            return .shiftJIS
        case .eucJP:
            return .japaneseEUC
        case .eucKR:
            return Self.cfEncoding(CFStringEncodings.EUC_KR)
        case .windows1252:
            return .windowsCP1252
        case .isoLatin1:
            return .isoLatin1
        }
    }

    static func cfEncoding(_ encoding: CFStringEncodings) -> String.Encoding {
        String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(encoding.rawValue))
        )
    }

    init?(nsEncoding: UInt) {
        let target = String.Encoding(rawValue: nsEncoding)
        switch target {
        case .utf8:
            self = .utf8
        case .utf16LittleEndian, .utf16:
            self = .utf16LE
        case .utf16BigEndian:
            self = .utf16BE
        case .utf32LittleEndian, .utf32:
            self = .utf32LE
        case .utf32BigEndian:
            self = .utf32BE
        case .shiftJIS:
            self = .shiftJIS
        case .japaneseEUC:
            self = .eucJP
        case .windowsCP1252:
            self = .windows1252
        case .isoLatin1:
            self = .isoLatin1
        default:
            let cfEnc = CFStringConvertNSStringEncodingToEncoding(nsEncoding)
            switch cfEnc {
            case CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue),
                 CFStringEncoding(CFStringEncodings.GBK_95.rawValue),
                 CFStringEncoding(CFStringEncodings.GB_2312_80.rawValue),
                 CFStringEncoding(CFStringEncodings.EUC_CN.rawValue):
                self = .gb18030
            case CFStringEncoding(CFStringEncodings.big5.rawValue),
                 CFStringEncoding(CFStringEncodings.big5_HKSCS_1999.rawValue),
                 CFStringEncoding(CFStringEncodings.big5_E.rawValue):
                self = .big5
            case CFStringEncoding(CFStringEncodings.EUC_KR.rawValue),
                 CFStringEncoding(CFStringEncodings.dosKorean.rawValue):
                self = .eucKR
            default:
                return nil
            }
        }
    }
}

public struct SubtitleLoadedFile: Sendable {
    public let data: Data
    public let text: String
    public let encoding: DetectedEncoding
    public let fileSizeBytes: Int
    public let wasTruncated: Bool
}

public enum SubtitleLoadError: LocalizedError {
    case emptyOrUnreadable
    case unsupportedEncoding

    public var errorDescription: String? {
        switch self {
        case .emptyOrUnreadable:
            return "无法读取该字幕文件"
        case .unsupportedEncoding:
            return "无法识别该字幕文件的字符编码"
        }
    }
}

public enum SubtitleEncodingDetector {
    public static let maximumPreviewBytes = 8 * 1024 * 1024

    private static let commonChineseScalars: Set<UnicodeScalar> = Set(
        (
            "的一是在不了有和人这中大为上个国我以要他时来用们生到作地于出就分对成会可主发年动同工也能下过子说产种面而方后多定行学法所民得经十三之进着等部度家电力里如水化高自二理起小物现实加量都两体制机当使点从业本去把性好应开它合还因由其些然前外天政四日那社义事平形相全表间样与关各重新线内数正心反你明看原又么利比或但质气第向道命此变条只没结解问意建月公无系军很情者最立代想已通并提直题党程展五果料象员革位入常文总次品式活设及管特件长求老头基资边流路级少图山统接知较将组见计别她手角期根论运农指几九区强放决西被干做必战先回则任取据处队南给色光门即保治北造百规热领七海口东导器压志世金增争济阶油思术极交受联什认六共权收证改清己美再采转更单风切打白教速花带安场身车例真务具万每目至达走积示议声报斗完类离华名确才科张信马节话米整空元况今集温传土许步群广石记需段研界拉林律叫且究观越织装影算低持音众书布复容儿须际商非验连断深难近矿千周委素技备半办青省列习响约支般史感劳便团往酸历市克何除消构府称太准精值号率族维划选标写存候毛亲快效斯院查江型眼王按格养易置派层片始却专状育厂京识适属圆包火住调满县局照参红细引听该铁价严"
            + "們這來對開關樣點麼裡還讓聽說會沒個時過後發進種機當從應開與關線內數見別頭邊統將組見計別處隊給門導壓濟術極認權證轉風場車務萬達議聲報鬥類離華確張馬節話整況傳許廣記際連斷難礦週備辦響約歷構稱準號維劃選標寫親檢視院壓養層專狀廠識屬圓調滿縣參紅細該鐵價嚴請問謝謝對不起什麼怎麼為什麼哪裡這裡那裡他們我們你們她們覺得知道喜歡希望開始結束時間電影字幕翻譯雙語繁體簡體"
        ).unicodeScalars
    )

    public static func loadFile(
        from url: URL,
        forcedEncoding: DetectedEncoding? = nil
    ) throws -> SubtitleLoadedFile {
        let resourceValues = try? url.resourceValues(forKeys: [.fileSizeKey])
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        let rawData = try handle.read(upToCount: maximumPreviewBytes + 1) ?? Data()
        let wasTruncated = rawData.count > maximumPreviewBytes
        let previewData = wasTruncated ? Data(rawData.prefix(maximumPreviewBytes)) : rawData
        let totalSize = resourceValues?.fileSize ?? rawData.count

        let decoded: (text: String, encoding: DetectedEncoding)
        if let forcedEncoding {
            guard let text = decode(previewData, as: forcedEncoding) else {
                throw SubtitleLoadError.unsupportedEncoding
            }
            decoded = (text, forcedEncoding)
        } else {
            guard let autoDecoded = detectAndDecode(previewData) else {
                throw SubtitleLoadError.unsupportedEncoding
            }
            decoded = autoDecoded
        }

        return SubtitleLoadedFile(
            data: previewData,
            text: normalizeLineEndings(stripLeadingBOM(decoded.text)),
            encoding: decoded.encoding,
            fileSizeBytes: totalSize,
            wasTruncated: wasTruncated
        )
    }

    public static func decode(_ data: Data, as encoding: DetectedEncoding) -> String? {
        if data.isEmpty { return "" }
        if encoding == .big5 {
            if let str = String(data: data, encoding: DetectedEncoding.cfEncoding(.big5_HKSCS_1999)) {
                return normalizeLineEndings(stripLeadingBOM(str))
            }
            if let str = String(data: data, encoding: DetectedEncoding.cfEncoding(.big5)) {
                return normalizeLineEndings(stripLeadingBOM(str))
            }
            return nil
        }
        guard let str = String(data: data, encoding: encoding.stringEncoding) else {
            return nil
        }
        return normalizeLineEndings(stripLeadingBOM(str))
    }

    public static func detectAndDecode(_ data: Data) -> (text: String, encoding: DetectedEncoding)? {
        if data.isEmpty {
            return ("", .utf8)
        }

        // 1. Explicit BOM checks
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            let body = data.dropFirst(3)
            if let text = String(data: body, encoding: .utf8) {
                return (text, .utf8BOM)
            }
        }
        if data.starts(with: [0x00, 0x00, 0xFE, 0xFF]),
           let text = String(data: data, encoding: .utf32BigEndian) {
            return (text, .utf32BE)
        }
        if data.starts(with: [0xFF, 0xFE, 0x00, 0x00]),
           let text = String(data: data, encoding: .utf32LittleEndian) {
            return (text, .utf32LE)
        }
        if data.starts(with: [0xFE, 0xFF]),
           let text = String(data: data, encoding: .utf16BigEndian) {
            return (text, .utf16BE)
        }
        if data.starts(with: [0xFF, 0xFE]),
           let text = String(data: data, encoding: .utf16LittleEndian) {
            return (text, .utf16LE)
        }

        // 2. Heuristic UTF-16 without BOM (frequent alternating 0x00 bytes on ASCII timestamps/newlines)
        if let utf16Guess = detectBOMlessUTF16(data) {
            return utf16Guess
        }

        // 3. Strict UTF-8 (fast path for >90% of modern subtitle files)
        if let utf8Text = String(data: data, encoding: .utf8) {
            return (utf8Text, .utf8)
        }

        // 4. Score legacy CJK & Western encodings on a prefix sample for speed and accuracy
        let sampleData = data.count > 65_536 ? Data(data.prefix(65_536)) : data

        var icuSuggested: DetectedEncoding?
        var converted: NSString?
        var usedLossy: ObjCBool = false
        let rawEncoding = NSString.stringEncoding(
            for: sampleData,
            encodingOptions: [.allowLossyKey: false],
            convertedString: &converted,
            usedLossyConversion: &usedLossy
        )
        if rawEncoding != 0, !usedLossy.boolValue {
            icuSuggested = DetectedEncoding(nsEncoding: rawEncoding)
        }

        let candidates: [DetectedEncoding] = [
            .gb18030,
            .big5,
            .shiftJIS,
            .eucJP,
            .eucKR,
            .windows1252,
            .isoLatin1,
        ]

        var bestEncoding: DetectedEncoding?
        var bestScore = -Double.infinity

        for candidate in candidates {
            guard let sampleText = decode(sampleData, as: candidate) else { continue }
            var score = scoreDecodedSample(sampleText, encoding: candidate)
            if candidate == icuSuggested {
                score += 18.0
            }
            if score > bestScore {
                bestScore = score
                bestEncoding = candidate
            }
        }

        if let bestEncoding, let fullText = decode(data, as: bestEncoding) {
            return (fullText, bestEncoding)
        }

        // Final fallback: tries remaining candidates against full data (in case 64KB cut mid-multibyte char)
        for fallback in candidates {
            if let fullText = decode(data, as: fallback) {
                return (fullText, fallback)
            }
        }

        return nil
    }

    private static func detectBOMlessUTF16(_ data: Data) -> (text: String, encoding: DetectedEncoding)? {
        guard data.count >= 8, data.count % 2 == 0 else { return nil }
        let sampleCount = min(data.count, 1024)
        var evenZeros = 0
        var oddZeros = 0
        for index in 0..<sampleCount {
            if data[index] == 0 {
                if index % 2 == 0 {
                    evenZeros += 1
                } else {
                    oddZeros += 1
                }
            }
        }
        let pairs = sampleCount / 2
        if oddZeros > pairs / 3, evenZeros < pairs / 10,
           let text = String(data: data, encoding: .utf16LittleEndian) {
            return (text, .utf16LE)
        }
        if evenZeros > pairs / 3, oddZeros < pairs / 10,
           let text = String(data: data, encoding: .utf16BigEndian) {
            return (text, .utf16BE)
        }
        return nil
    }

    private static func scoreDecodedSample(_ text: String, encoding: DetectedEncoding) -> Double {
        var commonCJCount = 0
        var rareCJCount = 0
        var kanaCount = 0
        var hangulCount = 0
        var latinExtendedCount = 0
        var penaltyCount = 0
        var nonASCIICount = 0

        for scalar in text.unicodeScalars.prefix(8_000) {
            let v = scalar.value
            if v < 0x80 {
                if v < 0x20 && v != 0x09 && v != 0x0A && v != 0x0D {
                    penaltyCount += 4
                }
                continue
            }
            nonASCIICount += 1

            if v == 0xFFFD || (0x0080...0x009F).contains(v) || (0xE000...0xF8FF).contains(v) {
                penaltyCount += 6
            } else if (0x3040...0x30FF).contains(v) {
                kanaCount += 1
            } else if (0xAC00...0xD7A3).contains(v) {
                hangulCount += 1
            } else if commonChineseScalars.contains(scalar) {
                commonCJCount += 1
            } else if (0x4E00...0x9FFF).contains(v) {
                rareCJCount += 1
            } else if (0x3400...0x4DBF).contains(v) || v >= 0x20000 {
                rareCJCount += 3
            } else if (0x00C0...0x024F).contains(v) {
                latinExtendedCount += 1
            }
        }

        guard nonASCIICount > 0 else {
            return encoding == .windows1252 ? 1 : 0
        }

        let n = Double(nonASCIICount)
        var score = 0.0

        switch encoding {
        case .gb18030, .big5:
            score += (Double(commonCJCount) / n) * 120.0
            score -= (Double(rareCJCount) / n) * 45.0
        case .shiftJIS, .eucJP:
            score += (Double(kanaCount) / n) * 140.0
            score += (Double(commonCJCount) / n) * 40.0
            score -= (Double(rareCJCount) / n) * 35.0
        case .eucKR:
            score += (Double(hangulCount) / n) * 145.0
        case .windows1252, .isoLatin1:
            // Western single-byte encodings turn CJK multibyte sequences into gibberish Latin-1 chars
            score += (Double(latinExtendedCount) / n) * 35.0
            if nonASCIICount > 24 && Double(latinExtendedCount) / n > 0.65 {
                // Consecutive high-bit bytes typical of multibyte CJK rather than accented European words
                score -= 30.0
            }
        default:
            break
        }

        score -= Double(penaltyCount) * 8.0
        return score
    }

    private static func stripLeadingBOM(_ string: String) -> String {
        if string.hasPrefix("\u{FEFF}") {
            return String(string.dropFirst())
        }
        return string
    }

    private static func normalizeLineEndings(_ string: String) -> String {
        string
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }
}
