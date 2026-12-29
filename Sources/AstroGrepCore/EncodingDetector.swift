import Foundation

/// 提供給 UI 選擇的編碼選項
public struct TextEncodingOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    public static let auto = TextEncodingOption(id: "auto", name: "自動偵測")
    public static let all: [TextEncodingOption] = [
        auto,
        .init(id: "utf-8", name: "UTF-8"),
        .init(id: "utf-16", name: "UTF-16"),
        .init(id: "utf-16-le", name: "UTF-16 LE"),
        .init(id: "utf-16-be", name: "UTF-16 BE"),
        .init(id: "big5", name: "Big5"),
        .init(id: "gb18030", name: "GB18030"),
        .init(id: "shift-jis", name: "Shift-JIS"),
        .init(id: "euc-kr", name: "EUC-KR"),
        .init(id: "windows-1252", name: "Windows-1252"),
        .init(id: "iso-8859-1", name: "ISO-8859-1"),
    ]

    public static func name(for id: String) -> String {
        all.first { $0.id == id }?.name ?? id
    }
}

/// 文字編碼偵測與解碼
public enum EncodingDetector {
    public struct DecodeResult: Sendable, Equatable {
        public let text: String
        public let encodingName: String
    }

    /// 將選項 id 轉成 Foundation 的 String.Encoding
    static func stringEncoding(for id: String) -> String.Encoding? {
        switch id {
        case "utf-8": return .utf8
        case "utf-16": return .utf16
        case "utf-16-le": return .utf16LittleEndian
        case "utf-16-be": return .utf16BigEndian
        case "big5": return cjkEncoding(CFStringEncodings.big5)
        case "gb18030": return cjkEncoding(CFStringEncodings.GB_18030_2000)
        case "shift-jis": return .shiftJIS
        case "euc-kr": return cjkEncoding(CFStringEncodings.EUC_KR)
        case "windows-1252": return .windowsCP1252
        case "iso-8859-1": return .isoLatin1
        default: return nil
        }
    }

    private static func cjkEncoding(_ enc: CFStringEncodings) -> String.Encoding {
        let cf = CFStringEncoding(enc.rawValue)
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))
    }

    /// 解碼資料。`preferred` 為 "auto" 時自動偵測；`allowBinary` 為 false 時二進位資料回傳 nil
    public static func decode(data: Data, preferred: String = "auto", allowBinary: Bool = false) -> DecodeResult? {
        if data.isEmpty { return DecodeResult(text: "", encodingName: "UTF-8") }

        // 1. 使用者指定編碼（BOM 仍優先，例如指定的 utf-16 可處理有 BOM 的檔案）
        if preferred != "auto" {
            guard let enc = stringEncoding(for: preferred) else { return nil }
            if let bom = decodeByBOM(data) {
                if preferred.hasPrefix("utf-16") || preferred == "utf-8" { return bom }
            }
            if let text = String(data: data, encoding: enc) {
                return DecodeResult(text: text, encodingName: TextEncodingOption.name(for: preferred))
            }
            return nil
        }

        // 2. 自動：先看 BOM
        if let bom = decodeByBOM(data) { return bom }

        // 3. 含 NUL 位元組：嘗試無 BOM 的 UTF-16，否則視為二進位
        if data.contains(0) {
            if let utf16 = decodeUTF16WithoutBOM(data) { return utf16 }
            if allowBinary {
                return DecodeResult(text: String(data: data, encoding: .isoLatin1) ?? "", encodingName: "二進位")
            }
            return nil
        }

        // 4. 明顯的二進位（大量控制字元）
        if isLikelyBinary(data) {
            if allowBinary {
                return DecodeResult(text: String(data: data, encoding: .isoLatin1) ?? "", encodingName: "二進位")
            }
            return nil
        }

        // 5. 嚴格 UTF-8
        if let text = String(data: data, encoding: .utf8) {
            return DecodeResult(text: text, encodingName: "UTF-8")
        }

        // 6. 常見 CJK 編碼：以「合理字元比例」評分，取最佳者；同分時依序偏好 Big5、GB18030…
        let candidates: [(id: String, enc: String.Encoding)] = [
            ("big5", cjkEncoding(CFStringEncodings.big5)),
            ("gb18030", cjkEncoding(CFStringEncodings.GB_18030_2000)),
            ("shift-jis", .shiftJIS),
            ("euc-kr", cjkEncoding(CFStringEncodings.EUC_KR)),
        ]
        var best: (text: String, name: String, score: Double)?
        for c in candidates {
            guard let text = String(data: data, encoding: c.enc) else { continue }
            let score = plausibilityScore(text)
            if score < 0.7 { continue }
            if best == nil || score > best!.score + 0.0001 {
                best = (text, TextEncodingOption.name(for: c.id), score)
            }
        }
        if let best { return DecodeResult(text: best.text, encodingName: best.name) }

        // 7. 最後退回 Windows-1252（幾乎任何位元組都能解碼）
        if let text = String(data: data, encoding: .windowsCP1252) {
            return DecodeResult(text: text, encodingName: "Windows-1252")
        }
        return nil
    }

    // MARK: - BOM

    private static func decodeByBOM(_ data: Data) -> DecodeResult? {
        let bytes = [UInt8](data.prefix(4))
        if bytes.count >= 3, bytes[0] == 0xEF, bytes[1] == 0xBB, bytes[2] == 0xBF {
            if let t = String(data: data.dropFirst(3), encoding: .utf8) { return DecodeResult(text: t, encodingName: "UTF-8") }
            return nil
        }
        if bytes.count >= 2, bytes[0] == 0xFF, bytes[1] == 0xFE {
            if bytes.count >= 4, bytes[2] == 0x00, bytes[3] == 0x00 {
                if let t = String(data: data.dropFirst(4), encoding: .utf32LittleEndian) { return DecodeResult(text: t, encodingName: "UTF-32 LE") }
            }
            if let t = String(data: data.dropFirst(2), encoding: .utf16LittleEndian) { return DecodeResult(text: t, encodingName: "UTF-16 LE") }
            return nil
        }
        if bytes.count >= 2, bytes[0] == 0xFE, bytes[1] == 0xFF {
            if let t = String(data: data.dropFirst(2), encoding: .utf16BigEndian) { return DecodeResult(text: t, encodingName: "UTF-16 BE") }
            return nil
        }
        return nil
    }

    // MARK: - 無 BOM 的 UTF-16 猜測

    /// 無 BOM 的 UTF-16：只接受 NUL 位元組明顯集中在同一側（ASCII 為主的文字）的情形，
    /// 以免把一般二進位檔誤判成 UTF-16。
    private static func decodeUTF16WithoutBOM(_ data: Data) -> DecodeResult? {
        guard data.count >= 4, data.count % 2 == 0 else { return nil }
        let bytes = [UInt8](data.prefix(65536))
        var evenZeros = 0
        var oddZeros = 0
        for (i, b) in bytes.enumerated() where b == 0 {
            if i % 2 == 0 { evenZeros += 1 } else { oddZeros += 1 }
        }
        let threshold = max(1, bytes.count / 8)
        let useLE: Bool
        if oddZeros >= threshold && oddZeros > evenZeros * 2 {
            useLE = true   // 低位元組在前：NUL 多位於奇數位置
        } else if evenZeros >= threshold && evenZeros > oddZeros * 2 {
            useLE = false  // 高位元組在前：NUL 多位於偶數位置
        } else {
            return nil
        }
        let encoding: String.Encoding = useLE ? .utf16LittleEndian : .utf16BigEndian
        guard let text = String(data: data, encoding: encoding) else { return nil }
        guard countControlCharacters(text) == 0, plausibilityScore(text) >= 0.95 else { return nil }
        return DecodeResult(text: text, encodingName: useLE ? "UTF-16 LE" : "UTF-16 BE")
    }

    private static func countControlCharacters(_ s: String) -> Int {
        var count = 0
        for u in s.unicodeScalars where u.value < 0x20 && u.value != 0x09 && u.value != 0x0A && u.value != 0x0D {
            count += 1
        }
        return count
    }

    // MARK: - 二進位判斷與評分

    static func isLikelyBinary(_ data: Data) -> Bool {
        let sample = data.prefix(8192)
        guard !sample.isEmpty else { return false }
        var control = 0
        for b in sample {
            // 0x00 已在前面處理；其餘不可列印的控制字元
            if (b < 0x09) || (b >= 0x0E && b < 0x20) || b == 0x7F {
                control += 1
            }
        }
        return Double(control) / Double(sample.count) > 0.05
    }

    /// 評估解碼後文字是否像正常文字（0~1）：ASCII 可列印、CJK 統一漢字、中文標點視為合理
    static func plausibilityScore(_ text: String) -> Double {
        var good = 0
        var total = 0
        for u in text.unicodeScalars.prefix(4000) {
            let v = u.value
            if v == 0x09 || v == 0x0A || v == 0x0D { total += 1; good += 1; continue }
            total += 1
            if v >= 0x20 && v <= 0x7E { good += 1; continue }
            if v >= 0x4E00 && v <= 0x9FFF { good += 1; continue }
            if v >= 0x3000 && v <= 0x303F { good += 1; continue }
            if v >= 0xFF01 && v <= 0xFF5E { good += 1; continue }
            if v >= 0x2000 && v <= 0x206F { good += 1; continue }
            if v >= 0x3400 && v <= 0x4DBF { good += 1; continue }
            if v < 0x20 { continue } // 控制字元扣分
        }
        guard total > 0 else { return 0 }
        return Double(good) / Double(total)
    }
}
