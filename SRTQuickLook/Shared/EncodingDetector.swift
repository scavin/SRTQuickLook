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
    case koreanCP949 = "EUC-KR / CP949"
    case windows1251 = "Windows-1251 (Cyrillic)"
    case windows1250 = "Windows-1250 (Central EU)"
    case windows1252 = "Windows-1252 (Western)"
    case windows1254 = "Windows-1254 (Turkish)"
    case windows1256 = "Windows-1256 (Arabic)"
    case isoLatin1 = "ISO-8859-1"

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .koreanCP949: "CP949"
        case .windows1251: "Windows-1251"
        case .windows1250: "Windows-1250"
        case .windows1252: "Windows-1252"
        case .windows1254: "Windows-1254"
        case .windows1256: "Windows-1256"
        default: rawValue
        }
    }

    public static let manualChoices: [DetectedEncoding] = [
        .utf8,
        .gb18030,
        .big5,
        .shiftJIS,
        .koreanCP949,
        .windows1251,
        .windows1250,
        .windows1252,
        .windows1254,
        .windows1256,
        .utf16LE,
        .utf16BE,
        .eucJP,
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
            return Self.cfEncoding(.GB_18030_2000)
        case .big5:
            return Self.cfEncoding(.big5_HKSCS_1999)
        case .shiftJIS:
            return .shiftJIS
        case .eucJP:
            return .japaneseEUC
        case .koreanCP949:
            return Self.cfEncoding(.dosKorean)
        case .windows1251:
            return .windowsCP1251
        case .windows1250:
            return .windowsCP1250
        case .windows1252:
            return .windowsCP1252
        case .windows1254:
            return Self.cfEncoding(.windowsLatin5)
        case .windows1256:
            return Self.cfEncoding(.windowsArabic)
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
        case .windowsCP1251:
            self = .windows1251
        case .windowsCP1250:
            self = .windows1250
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
                self = .koreanCP949
            case CFStringEncoding(CFStringEncodings.windowsCyrillic.rawValue),
                 CFStringEncoding(CFStringEncodings.isoLatinCyrillic.rawValue),
                 CFStringEncoding(CFStringEncodings.KOI8_R.rawValue):
                self = .windows1251
            case CFStringEncoding(CFStringEncodings.windowsLatin2.rawValue),
                 CFStringEncoding(CFStringEncodings.isoLatin2.rawValue):
                self = .windows1250
            case CFStringEncoding(CFStringEncodings.windowsLatin5.rawValue),
                 CFStringEncoding(CFStringEncodings.isoLatin5.rawValue):
                self = .windows1254
            case CFStringEncoding(CFStringEncodings.windowsArabic.rawValue),
                 CFStringEncoding(CFStringEncodings.isoLatinArabic.rawValue):
                self = .windows1256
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
            return SubtitleL10n.unreadableFileError
        case .unsupportedEncoding:
            return SubtitleL10n.unsupportedEncodingError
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

    private static let turkishSpecificScalars: Set<UnicodeScalar> = Set("ğĞıİşŞ".unicodeScalars)

    private static let commonKoreanScalars: Set<UnicodeScalar> = Set(
        "가나다라마바사아자차카타파하거너더러머버서어저처커터퍼허고노도로모보소오조초코토포호구누두루무부수우주추쿠투푸후그느드르므브스으즈츠크트프흐기니디리미비시이지치키티피히은는이가을를에의도와과로으로만고서면지않있없하되수것들우리그저말생각사람시간년월일분초영화자막번역안녕오늘내일정말좋같보듣알모르대한국민서울사랑마음세상길집물불바람하늘땅바다산강꽃나무새별달해밤낮아침저녁봄여름가을겨울합시다습니니까어요네요군요겠었였했됐왔갔봤줬했어했지할한함해해서해야했던하고하는하니하면하자할까함께다시또더잘못안왜어디언제누구무엇어떻어떤모든각다른새로크작많적높낮길짧빠르느리밝어둡따뜻차가운기쁘슬프행복건강평화자유희망꿈미래과거현재시작끝문제가장매우아주조금너무항상자주가끔전혀이미벌써아직곧바로지금여기거기저기위아래앞뒤안밖옆사이속끝처음마지막번개소리빛색깔모양크기무게속도거리방향위치장소방법이유목적결과원인과정상태변화관계차이공통점특징장점단점중요필요가능불가능확실분명당연자연스럽특별보통일반평범복잡단순간단어렵쉽편리불편안전위험깨끗더럽조용시끄럽넓좁깊얕두껍얇무겁가볍딱딱부드럽거칠매끄럽달쓰짜시다맵싱겁맛있멋있예쁘아름답귀엽착하친절정직성실부지런용감지혜롭현명똑똑어리석게으르욕심화나짜증걱정불안두렵무섭외롭심심재미있즐겁신나반갑고맙미안죄송실례부탁감사축하환영인사약속계획준비노력성공실패경험기억추억습관문화역사과학기술예술음악노래춤그림사진책신문방송인터넷컴퓨터전화편지선물돈가격시간표약병원학교회사공장가게시장은행우체국경찰소방서도서관박물관극장공원운동장역공항항구다리도로차기차버스비행기배자전거걸음달리점프수영운동게임놀이여행휴식잠꿈식사밥빵국물차커피우유과일야채고기생선계란소금설탕옷신발모자가방안경시계우산열쇠문창문벽바닥천장지붕방부엌화장실침대의자책상식탁소파냉장고세탁기텔레비전라디오카메라종이연필펜가위칼숟가락젓가락컵접시그릇냄비"
            .unicodeScalars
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
        switch encoding {
        case .big5:
            if let str = String(data: data, encoding: DetectedEncoding.cfEncoding(.big5_HKSCS_1999)) {
                return normalizeLineEndings(stripLeadingBOM(str))
            }
            if let str = String(data: data, encoding: DetectedEncoding.cfEncoding(.big5)) {
                return normalizeLineEndings(stripLeadingBOM(str))
            }
            return nil
        case .koreanCP949:
            if let str = String(data: data, encoding: DetectedEncoding.cfEncoding(.dosKorean)) {
                return normalizeLineEndings(stripLeadingBOM(str))
            }
            if let str = String(data: data, encoding: DetectedEncoding.cfEncoding(.EUC_KR)) {
                return normalizeLineEndings(stripLeadingBOM(str))
            }
            return nil
        default:
            guard let str = String(data: data, encoding: encoding.stringEncoding) else {
                return nil
            }
            return normalizeLineEndings(stripLeadingBOM(str))
        }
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

        // 2. Heuristic UTF-16 without BOM
        if let utf16Guess = detectBOMlessUTF16(data) {
            return utf16Guess
        }

        // 3. Strict UTF-8 (fast path for modern files)
        if let utf8Text = String(data: data, encoding: .utf8) {
            return (utf8Text, .utf8)
        }

        // 4. Legacy global encodings (CJK, Cyrillic, Arabic, Central/Western European, Turkish)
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
            .koreanCP949,
            .windows1251,
            .windows1256,
            .windows1250,
            .windows1254,
            .windows1252,
            .isoLatin1,
        ]

        var bestEncoding: DetectedEncoding?
        var bestScore = -Double.infinity

        for candidate in candidates {
            guard let sampleText = decode(sampleData, as: candidate) else { continue }
            var score = scoreDecodedSample(sampleText, encoding: candidate)
            if candidate == icuSuggested {
                score += 32.0
            }
            if score > bestScore {
                bestScore = score
                bestEncoding = candidate
            }
        }

        if let bestEncoding, let fullText = decode(data, as: bestEncoding) {
            return (fullText, bestEncoding)
        }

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
        var commonHangulCount = 0
        var rareHangulCount = 0
        var cyrillicLowerUpperCount = 0
        var arabicLetterCount = 0
        var latin1LetterCount = 0
        var latinExtACount = 0
        var turkishSpecificCount = 0
        var symbolBoxDrawingGarbage = 0
        var penaltyCount = 0
        var nonASCIICount = 0
        var asciiLetterCount = 0

        for scalar in text.unicodeScalars.prefix(8_000) {
            let v = scalar.value
            if v < 0x80 {
                if (0x41...0x5A).contains(v) || (0x61...0x7A).contains(v) {
                    asciiLetterCount += 1
                } else if v < 0x20 && v != 0x09 && v != 0x0A && v != 0x0D {
                    penaltyCount += 4
                }
                continue
            }
            nonASCIICount += 1

            if v == 0xFFFD || (0x0080...0x009F).contains(v) || (0xE000...0xF8FF).contains(v) {
                penaltyCount += 6
            } else if (0x3040...0x30FF).contains(v) {
                kanaCount += 1
            } else if commonKoreanScalars.contains(scalar) {
                commonHangulCount += 1
            } else if (0xAC00...0xD7A3).contains(v) {
                rareHangulCount += 1
            } else if commonChineseScalars.contains(scalar) {
                commonCJCount += 1
            } else if (0x4E00...0x9FFF).contains(v) {
                rareCJCount += 1
            } else if (0x3400...0x4DBF).contains(v) || v >= 0x20000 {
                rareCJCount += 3
            } else if (0x0410...0x044F).contains(v) || v == 0x0401 || v == 0x0451 || (0x0404...0x0407).contains(v) || (0x0454...0x0457).contains(v) {
                cyrillicLowerUpperCount += 1
            } else if (0x0621...0x064A).contains(v) || (0x067E...0x06CC).contains(v) {
                arabicLetterCount += 1
            } else if turkishSpecificScalars.contains(scalar) {
                turkishSpecificCount += 1
                latinExtACount += 1
            } else if (0x0100...0x017F).contains(v) {
                latinExtACount += 1
            } else if (0x00C0...0x00FF).contains(v) && v != 0x00D7 && v != 0x00F7 {
                latin1LetterCount += 1
            } else if (0x00A0...0x00BF).contains(v) || (0x2010...0x25FF).contains(v) {
                symbolBoxDrawingGarbage += 1
            }
        }

        guard nonASCIICount > 0 else {
            return encoding == .windows1252 ? 1 : 0
        }

        let n = Double(nonASCIICount)
        var score = 0.0

        switch encoding {
        case .gb18030, .big5:
            score += (Double(commonCJCount) / n) * 125.0
            score -= (Double(rareCJCount) / n) * 45.0
        case .shiftJIS, .eucJP:
            score += (Double(kanaCount) / n) * 145.0
            score += (Double(commonCJCount) / n) * 40.0
            score -= (Double(rareCJCount) / n) * 35.0
        case .koreanCP949:
            score += (Double(commonHangulCount) / n) * 145.0
            score -= (Double(rareHangulCount) / n) * 45.0
        case .windows1251:
            // Authentic Russian/Ukrainian text consists predominantly of Cyrillic letters rather than random punctuation
            score += (Double(cyrillicLowerUpperCount) / n) * 95.0
            score -= (Double(symbolBoxDrawingGarbage) / n) * 45.0
        case .windows1256:
            score += (Double(arabicLetterCount) / n) * 95.0
            score -= (Double(symbolBoxDrawingGarbage) / n) * 45.0
        case .windows1250:
            if asciiLetterCount > nonASCIICount {
                score += (Double(latinExtACount + latin1LetterCount) / n) * 70.0
            } else {
                score -= 25.0
            }
            score -= (Double(symbolBoxDrawingGarbage) / n) * 40.0
        case .windows1254:
            if asciiLetterCount > nonASCIICount {
                score += (Double(turkishSpecificCount) / n) * 90.0
                score += (Double(latin1LetterCount) / n) * 55.0
            } else {
                score -= 25.0
            }
            score -= (Double(symbolBoxDrawingGarbage) / n) * 40.0
        case .windows1252, .isoLatin1:
            // In genuine Spanish/French/Portuguese/German text, ASCII letters outnumber accented letters (>2:1)
            if asciiLetterCount > nonASCIICount {
                score += (Double(latin1LetterCount) / n) * 68.0
            } else {
                // High-density non-ASCII byte runs indicate Cyrillic/Arabic/CJK rather than Western European
                score -= 30.0
            }
            score -= (Double(symbolBoxDrawingGarbage) / n) * 40.0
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
