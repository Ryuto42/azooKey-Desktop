#if os(macOS)
import Foundation

public enum JapaneseReading {
    /// 文字列のひらがなの読みを推定する。英数字と記号はそのまま残す
    public static func reading(of text: String) -> String {
        let source = text as NSString
        let tokenizer = CFStringTokenizerCreate(
            nil,
            text as CFString,
            CFRange(location: 0, length: source.length),
            kCFStringTokenizerUnitWordBoundary,
            Locale(identifier: "ja") as CFLocale
        )
        var result = ""
        var end = 0
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            if range.location > end {
                result += source.substring(with: NSRange(location: end, length: range.location - end))
            }
            end = range.location + range.length
            let token = source.substring(with: NSRange(location: range.location, length: range.length))
            if token.allSatisfy(\.isASCII) || !token.contains(where: \.isLetter) {
                result += token
            } else if let latin = CFStringTokenizerCopyCurrentTokenAttribute(tokenizer, kCFStringTokenizerAttributeLatinTranscription) as? String,
                      let hiragana = latin.applyingTransform(.latinToHiragana, reverse: false) {
                result += hiragana
            } else {
                result += token
            }
        }
        if end < source.length {
            result += source.substring(from: end)
        }
        return result
    }
}
#endif
