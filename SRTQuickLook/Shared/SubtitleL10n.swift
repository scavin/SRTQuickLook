import Foundation

public enum SubtitleL10n {
    public enum Language {
        case en
        case zhHans
        case zhHant
        case ja
        case ko
        case es
        case pt
        case ru
        case ar
        case fr
        case de
        case tr
        case pl
    }

    public static var current: Language {
        resolveLanguage(from: Locale.preferredLanguages)
    }

    public static func resolveLanguage(from preferredLanguages: [String]) -> Language {
        for identifier in preferredLanguages {
            let lower = identifier.lowercased().replacingOccurrences(of: "_", with: "-")
            if lower.hasPrefix("zh") {
                if lower.contains("hant") || lower.contains("tw") || lower.contains("hk") || lower.contains("mo") {
                    return .zhHant
                }
                return .zhHans
            }
            let prefix = String(lower.split(separator: "-").first ?? "")
            switch prefix {
            case "en": return .en
            case "ja": return .ja
            case "ko": return .ko
            case "es": return .es
            case "pt": return .pt
            case "ru", "uk", "be": return .ru
            case "ar", "fa": return .ar
            case "fr": return .fr
            case "de": return .de
            case "tr": return .tr
            case "pl": return .pl
            default: continue
            }
        }
        return .en
    }

    public static func cueCount(_ count: Int, language: Language = current) -> String {
        let formatted = NumberFormatter.localizedString(from: NSNumber(value: count), number: .decimal)
        switch language {
        case .en: return count == 1 ? "1 cue" : "\(formatted) cues"
        case .zhHans: return "\(formatted) 项"
        case .zhHant: return "\(formatted) 項"
        case .ja: return "\(formatted) 件"
        case .ko: return "\(formatted)개"
        case .es: return count == 1 ? "1 línea" : "\(formatted) líneas"
        case .pt: return count == 1 ? "1 legenda" : "\(formatted) legendas"
        case .ru: return "\(formatted) стр."
        case .ar: return "\(formatted) سطر"
        case .fr: return count == 1 ? "1 sous-titre" : "\(formatted) sous-titres"
        case .de: return count == 1 ? "1 Untertitel" : "\(formatted) Untertitel"
        case .tr: return "\(formatted) satır"
        case .pl: return "\(formatted) poz."
        }
    }

    public static func duration(_ text: String, language: Language = current) -> String {
        switch language {
        case .en: return "Duration \(text)"
        case .zhHans: return "时长 \(text)"
        case .zhHant: return "時長 \(text)"
        case .ja: return "長さ \(text)"
        case .ko: return "길이 \(text)"
        case .es: return "Duración \(text)"
        case .pt: return "Duração \(text)"
        case .ru: return "Длит. \(text)"
        case .ar: return "المدة \(text)"
        case .fr: return "Durée \(text)"
        case .de: return "Dauer \(text)"
        case .tr: return "Süre \(text)"
        case .pl: return "Czas \(text)"
        }
    }

    public static var truncatedNotice: String {
        switch current {
        case .en: "Truncated at 8 MB"
        case .zhHans: "已在 8 MB 处截断"
        case .zhHant: "已在 8 MB 處截斷"
        case .ja: "8 MB で切り詰め"
        case .ko: "8MB에서 잘림"
        case .es: "Truncado a 8 MB"
        case .pt: "Truncado em 8 MB"
        case .ru: "Обрезано на 8 МБ"
        case .ar: "تم الاقتصاص عند 8 ميجابايت"
        case .fr: "Tronqué à 8 Mo"
        case .de: "Bei 8 MB gekürzt"
        case .tr: "8 MB sınırında kesildi"
        case .pl: "Przycięto do 8 MB"
        }
    }

    public static func autoDetectEncoding(_ detected: String, language: Language = current) -> String {
        switch language {
        case .en: return "Auto-Detect (\(detected))"
        case .zhHans: return "自动识别 (\(detected))"
        case .zhHant: return "自動識別 (\(detected))"
        case .ja: return "自動検出 (\(detected))"
        case .ko: return "자동 감지 (\(detected))"
        case .es: return "Automático (\(detected))"
        case .pt: return "Automático (\(detected))"
        case .ru: return "Авто (\(detected))"
        case .ar: return "تلقائي (\(detected))"
        case .fr: return "Automatique (\(detected))"
        case .de: return "Automatisch (\(detected))"
        case .tr: return "Otomatik (\(detected))"
        case .pl: return "Automatycznie (\(detected))"
        }
    }

    public static var encodingTooltip: String {
        switch current {
        case .en: "Text Encoding (switch if characters look garbled)"
        case .zhHans: "字符编码（乱码时可手动切换）"
        case .zhHant: "字元編碼（亂碼時可手動切換）"
        case .ja: "文字エンコーディング（文字化け時に切り替え）"
        case .ko: "텍스트 인코딩 (글자가 깨질 때 변경)"
        case .es: "Codificación de texto"
        case .pt: "Codificação de texto"
        case .ru: "Кодировка текста"
        case .ar: "ترميز النص"
        case .fr: "Encodage du texte"
        case .de: "Textcodierung"
        case .tr: "Metin Kodlaması"
        case .pl: "Kodowanie tekstu"
        }
    }

    public static var copyWithTimestamps: String {
        switch current {
        case .en: "Copy with Timestamps"
        case .zhHans: "拷贝（含时间轴）"
        case .zhHant: "拷貝（含時間軸）"
        case .ja: "タイムスタンプ付きでコピー"
        case .ko: "타임스탬프와 함께 복사"
        case .es: "Copiar con marcas de tiempo"
        case .pt: "Copiar com tempos"
        case .ru: "Скопировать с таймкодами"
        case .ar: "نسخ مع التوقيت"
        case .fr: "Copier avec l’horodatage"
        case .de: "Mit Zeitstempeln kopieren"
        case .tr: "Zaman damgalarıyla kopyala"
        case .pl: "Kopiuj ze znacznikami czasu"
        }
    }

    public static var unreadableFileError: String {
        switch current {
        case .en: "Unable to read this subtitle file."
        case .zhHans: "无法读取该字幕文件。"
        case .zhHant: "無法讀取該字幕檔案。"
        case .ja: "字幕ファイルを読み込めません。"
        case .ko: "자막 파일을 읽을 수 없습니다."
        default: "Unable to read this subtitle file."
        }
    }

    public static var unsupportedEncodingError: String {
        switch current {
        case .en: "Unsupported text encoding."
        case .zhHans: "无法识别该字幕文件的字符编码。"
        case .zhHant: "無法識別該字幕檔案的字元編碼。"
        case .ja: "未対応の文字エンコーディングです。"
        case .ko: "지원되지 않는 텍스트 인코딩입니다."
        default: "Unsupported text encoding."
        }
    }
}
