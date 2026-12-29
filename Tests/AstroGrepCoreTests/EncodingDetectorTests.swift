import XCTest
@testable import AstroGrepCore

final class EncodingDetectorTests: XCTestCase {
    func testUTF8Plain() {
        let data = "hello 世界".data(using: .utf8)!
        let r = EncodingDetector.decode(data: data)
        XCTAssertEqual(r?.text, "hello 世界")
        XCTAssertEqual(r?.encodingName, "UTF-8")
    }

    func testUTF8WithBOM() {
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append("abc".data(using: .utf8)!)
        let r = EncodingDetector.decode(data: data)
        XCTAssertEqual(r?.text, "abc")
        XCTAssertEqual(r?.encodingName, "UTF-8")
    }

    func testUTF16LEWithBOM() {
        var data = Data([0xFF, 0xFE])
        data.append("Hello 世界".data(using: .utf16LittleEndian)!)
        let r = EncodingDetector.decode(data: data)
        XCTAssertEqual(r?.text, "Hello 世界")
        XCTAssertEqual(r?.encodingName, "UTF-16 LE")
    }

    func testUTF16BEWithBOM() {
        var data = Data([0xFE, 0xFF])
        data.append("Hello 世界".data(using: .utf16BigEndian)!)
        let r = EncodingDetector.decode(data: data)
        XCTAssertEqual(r?.text, "Hello 世界")
        XCTAssertEqual(r?.encodingName, "UTF-16 BE")
    }

    func testUTF16WithoutBOM() {
        let data = "plain utf16 text".data(using: .utf16LittleEndian)!
        let r = EncodingDetector.decode(data: data)
        XCTAssertEqual(r?.text, "plain utf16 text")
        XCTAssertEqual(r?.encodingName, "UTF-16 LE")
    }

    func testBig5AutoDetection() {
        let ns = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.big5.rawValue))
        let original = "繁體中文測試，這是一段 Big5 編碼的文字。"
        let data = original.data(using: String.Encoding(rawValue: ns))!
        let r = EncodingDetector.decode(data: data)
        XCTAssertEqual(r?.text, original)
        XCTAssertEqual(r?.encodingName, "Big5")
    }

    func testPreferredGB18030() {
        let ns = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        let original = "简体中文测试，这是一段 GB18030 编码的文字。"
        let data = original.data(using: String.Encoding(rawValue: ns))!
        let r = EncodingDetector.decode(data: data, preferred: "gb18030")
        XCTAssertEqual(r?.text, original)
        XCTAssertEqual(r?.encodingName, "GB18030")
    }

    func testPreferredEncodingMismatchReturnsNil() {
        let ns = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.big5.rawValue))
        let data = "繁體中文".data(using: String.Encoding(rawValue: ns))!
        XCTAssertNil(EncodingDetector.decode(data: data, preferred: "utf-8"))
    }

    func testBinaryDataSkipped() {
        let data = Data([0x00, 0x01, 0x02, 0xFF, 0x00, 0x10, 0x00, 0x7F])
        XCTAssertNil(EncodingDetector.decode(data: data))
    }

    func testBinaryDataAllowedWhenRequested() {
        let data = Data([0x00, 0x01, 0x02, 0xFF, 0x00, 0x10, 0x00, 0x7F])
        let r = EncodingDetector.decode(data: data, allowBinary: true)
        XCTAssertNotNil(r)
    }

    func testControlCharacterHeavyDataTreatedAsBinary() {
        let data = Data(repeating: 0x01, count: 100)
        XCTAssertNil(EncodingDetector.decode(data: data))
    }
}
