/// 開き括弧と閉じ括弧の対応
public enum BracketPair {
    /// `text`が開き括弧1文字なら、対になる閉じ括弧
    public static func closing(for text: String) -> String? {
        pairs[text]
    }

    /// `text`が空の括弧の組（`（）`、`「」`）で終わっていれば、その閉じ括弧
    public static func closingOfEmptyPair(atEndOf text: String) -> String? {
        guard text.count >= 2 else {
            return nil
        }
        let closing = String(text.suffix(1))
        return pairs[String(text.dropLast().suffix(1))] == closing ? closing : nil
    }

    /// `text`の中で最後に開いたまま閉じていない括弧の、閉じ括弧
    public static func unclosedClosing(in text: String) -> String? {
        var opened: [String] = []
        for character in text {
            let c = String(character)
            if let closing = pairs[c] {
                opened.append(closing)
            } else if opened.last == c {
                opened.removeLast()
            }
        }
        return opened.last
    }

    /// 空の括弧の組を、変換候補に出す順に並べたもの
    public static let emptyPairs = ["（）", "()", "「」", "『』", "【】", "［］", "[]", "｛｝", "{}", "〔〕", "〈〉", "《》", "“”", "‘’"]

    private static let pairs: [String: String] = [
        "（": "）", "「": "」", "『": "』", "【": "】", "［": "］", "｛": "｝", "〔": "〕", "〈": "〉", "《": "》",
        "〘": "〙", "〚": "〛", "｢": "｣", "(": ")", "[": "]", "{": "}", "“": "”", "‘": "’",
    ]
}
