import Foundation

@main
enum SubtitleCoreTestRunner {
    private static var passed = 0
    private static var failed = 0

    static func expect(_ condition: @autoclosure () -> Bool, _ message: String, file: String = #file, line: Int = #line) {
        if condition() {
            passed += 1
        } else {
            failed += 1
            fputs("FAIL [\(URL(fileURLWithPath: file).lastPathComponent):\(line)] \(message)\n", stderr)
        }
    }

    static func main() {
        testSRTBilingualAndMarkup()
        testWebVTTWithStylesAndVoice()
        testASSVectorFilterAndSimultaneousMerge()
        testLRCChorusAndBilingualMerge()
        testMicroDVDAndSBV()
        testEncodingDetectionCJK()

        print("SubtitleCoreTests: \(passed) passed, \(failed) failed")
        if failed > 0 {
            exit(EXIT_FAILURE)
        }
    }

    private static func testSRTBilingualAndMarkup() {
        let srt = """
        1
        00:00:07,516 --> 00:00:10,200
        {\\an8}欢迎来到 Quick Look 字幕预览
        <i>Welcome to Quick Look Subtitle Preview</i>

        2
        00:00:12,050 --> 00:00:15,400
        支持双语分层与实时搜索 &amp; 一键复制
        Supports bilingual hierarchy &amp; live search
        """

        let cues = SubtitleParser.parseSRT(srt)
        expect(cues.count == 2, "Expected 2 SRT cues, got \(cues.count)")
        expect(cues.first?.startTimeText == "00:00:07.516", "Unexpected start timestamp")
        expect(cues.first?.primaryLine == "欢迎来到 Quick Look 字幕预览", "Primary line mismatch")
        expect(cues.first?.secondaryLines == ["Welcome to Quick Look Subtitle Preview"], "Secondary line mismatch")
        expect(cues.last?.primaryLine == "支持双语分层与实时搜索 & 一键复制", "HTML entity decoding failed")
    }

    private static func testWebVTTWithStylesAndVoice() {
        let vtt = """
        WEBVTT - Keynote Demo
        Language: zh-CN

        STYLE
        ::cue { color: yellow; }

        NOTE This comment block should be ignored

        intro
        00:20.500 --> 00:24.000 align:start line:0%
        <v Raffael>大家好，欢迎来到 WWDC！
        <c.sub>Hello everyone, welcome to WWDC!</c>
        """

        let result = SubtitleParser.parseVTT(vtt)
        expect(result.metadata.count == 2, "Expected 2 VTT metadata entries")
        expect(result.cues.count == 1, "Expected 1 VTT cue, got \(result.cues.count)")
        expect(result.cues.first?.speakerOrStyle == "Raffael", "Speaker voice tag extraction failed")
        expect(result.cues.first?.lines.count == 2, "Expected 2 lines in VTT cue")
    }

    private static func testASSVectorFilterAndSimultaneousMerge() {
        let ass = """
        [Script Info]
        Title: 漫游字幕组示范番剧 EP01
        ScriptType: v4.00+

        [V4+ Styles]
        Format: Name, Fontname, Fontsize
        Style: Default,PingFang SC,20

        [Events]
        Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
        Comment: 0,0:00:01.00,0:00:05.00,Default,,0,0,0,,Karaoke template
        Dialogue: 0,0:00:01.00,0:00:05.00,Logo,,0,0,0,,{\\p1\\pos(120,80)}m 0 0 l 100 0 100 100 0 100{\\p0}
        Dialogue: 0,0:00:06.20,0:00:09.85,CHN,凛,0,0,0,,{\\blur2\\fad(150,150)}今晚的星空真美啊
        Dialogue: 1,0:00:06.20,0:00:09.85,CHN,凛,0,0,0,,{\\blur8\\fad(150,150)}今晚的星空真美啊
        Dialogue: 0,0:00:06.20,0:00:09.85,ENG,凛,0,0,0,,{\\i1}The starry sky tonight is truly beautiful.{\\i0}
        """

        let result = SubtitleParser.parseASS(ass)
        expect(result.metadata.first?.value == "漫游字幕组示范番剧 EP01", "ASS Title metadata mismatch")
        expect(result.cues.count == 1, "Expected vector path & glow duplicate filtered and simultaneous bilingual merged into 1 cue, got \(result.cues.count)")
        expect(result.cues.first?.speakerOrStyle == "凛", "ASS actor name mismatch")
        expect(result.cues.first?.lines == ["今晚的星空真美啊", "The starry sky tonight is truly beautiful."], "ASS merged lines mismatch: \(result.cues.first?.lines ?? [])")
    }

    private static func testLRCChorusAndBilingualMerge() {
        let lrc = """
        [ti:晴天]
        [ar:周杰伦]
        [00:28.90][01:45.20]故事的小黄花
        [00:28.90]The little yellow flower of the story
        [00:32.15]从出生那年就飘着 <00:33.00>飘着
        """

        let result = SubtitleParser.parseLRC(lrc)
        expect(result.metadata.count == 2, "Expected 2 LRC metadata items")
        expect(result.cues.count == 3, "Expected 3 expanded/sorted LRC cues, got \(result.cues.count)")
        expect(result.cues.first?.lines.count == 2, "Expected bilingual LRC lines grouped at 00:28.90")
        expect(result.cues[1].plainText == "从出生那年就飘着 飘着", "Inline karaoke tag stripping failed")
    }

    private static func testMicroDVDAndSBV() {
        let sub = """
        {1}{1}25.000
        {25}{100}{Y:i}第一行字幕|Second line subtitle
        """
        let subResult = SubtitleParser.parseSUB(sub)
        expect(subResult.cues.count == 1, "Expected 1 MicroDVD cue")
        expect(subResult.cues.first?.startTimeMs == 1000, "Expected 1000ms at frame 25 @ 25fps")
        expect(subResult.cues.first?.lines.count == 2, "Expected pipe-split MicroDVD lines")

        let sbv = """
        0:00:02.500,0:00:05.000
        Hello YouTube captions[br]第二行字幕
        """
        let sbvCues = SubtitleParser.parseSBV(sbv)
        expect(sbvCues.count == 1 && sbvCues[0].lines.count == 2, "SBV parsing failed")
    }

    private static func testEncodingDetectionCJK() {
        let simplifiedSample = """
        1
        00:00:01,000 --> 00:00:04,000
        这是一个简体中文老电影字幕文件，用来测试编码自动识别是否准确，不会出现乱码问题。
        """
        let gbEncoding = DetectedEncoding.gb18030.stringEncoding
        if let gbData = simplifiedSample.data(using: gbEncoding) {
            let detected = SubtitleEncodingDetector.detectAndDecode(gbData)
            expect(detected?.encoding == .gb18030, "Expected GB18030, got \(String(describing: detected?.encoding))")
            expect(detected?.text.contains("简体中文老电影字幕文件") == true, "GB18030 decoded text mismatch")
        }

        let traditionalSample = """
        1
        00:00:01,000 --> 00:00:04,000
        這是一個繁體中文懷舊電影字幕檔案，用來測試大五碼自動識別是否準確，不會出現亂碼問題。
        """
        let big5Encoding = DetectedEncoding.big5.stringEncoding
        if let big5Data = traditionalSample.data(using: big5Encoding) {
            let detected = SubtitleEncodingDetector.detectAndDecode(big5Data)
            expect(detected?.encoding == .big5, "Expected Big5, got \(String(describing: detected?.encoding))")
            expect(detected?.text.contains("繁體中文懷舊電影字幕檔案") == true, "Big5 decoded text mismatch")
        }

        let japaneseSample = """
        1
        00:00:01,000 --> 00:00:04,000
        おはようございます。今日の天気はとても良いですね、一緒に映画を見ましょう。
        """
        if let sjisData = japaneseSample.data(using: .shiftJIS) {
            let detected = SubtitleEncodingDetector.detectAndDecode(sjisData)
            expect(detected?.encoding == .shiftJIS, "Expected Shift-JIS, got \(String(describing: detected?.encoding))")
            expect(detected?.text.contains("おはようございます") == true, "Shift-JIS decoded text mismatch")
        }
    }
}
