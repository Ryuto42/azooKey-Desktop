import Foundation

/// 消して打ち直した操作から学んだ、打ち間違えやすいキーの並び（`ki` → `kai`）。
/// 保存するのは間違えた箇所の前後数文字だけで、入力した文章は残さない
public final class TypoPatternStore {
    struct Pattern: Equatable {
        var wrong: String
        var right: String
        var count: Int
    }

    static let fileName = "typo_patterns.json"
    private static let maxPatterns = 300
    private static let maxEditLength = 2

    private let fileURL: URL?
    private var cache: [String: Int]?

    init(directoryURL: URL?) {
        self.fileURL = directoryURL?.appendingPathComponent(Self.fileName, isDirectory: false)
    }

    public static func reset(directoryURL: URL) {
        try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(Self.fileName, isDirectory: false))
    }

    func patterns(minCount: Int) -> [Pattern] {
        let counts = self.cache ?? self.load()
        self.cache = counts
        return counts.compactMap { key, count in
            let parts = key.split(separator: "\t", omittingEmptySubsequences: false)
            guard count >= minCount, parts.count == 2 else {
                return nil
            }
            return Pattern(wrong: String(parts[0]), right: String(parts[1]), count: count)
        }
        .sorted { $0.count > $1.count }
    }

    func record(wrong: String, right: String) {
        // 入力セッションごとに別のインスタンスが書くので、書く直前に読み直す
        var counts = self.load()
        counts[wrong + "\t" + right, default: 0] += 1
        if counts.count > Self.maxPatterns {
            for key in counts.sorted(by: { $0.value < $1.value }).prefix(counts.count - Self.maxPatterns).map(\.key) {
                counts[key] = nil
            }
        }
        self.cache = counts
        guard let fileURL, let data = try? JSONEncoder().encode(counts) else {
            return
        }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }

    private func load() -> [String: Int] {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else {
            return [:]
        }
        return (try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:]
    }

    /// 消したキーと打ち直したキーの違いを、前後1文字を含めた並びで返す（`kimasu`を消して`kaimasu` → `ki`と`kai`）
    static func edit(deleted: [Character], retyped: [Character], before: Character?) -> (wrong: String, right: String)? {
        guard !retyped.starts(with: deleted) else {
            return nil
        }
        // 打ち直しが消した分より大幅に短いなら、別の言葉に書き直している
        let lower = max(0, deleted.count - maxEditLength)
        let upper = min(retyped.count, deleted.count + maxEditLength)
        guard lower <= upper else {
            return nil
        }
        let lengths = lower ... upper
        var best: (wrong: String, right: String, size: Int)?
        for length in lengths {
            // 打ち直しの後に続けて打った分は、消した分と末尾がそろう長さで切り離す
            guard let found = self.window(deleted: deleted, retyped: Array(retyped.prefix(length)), before: before, requiresSharedEnding: length < retyped.count) else {
                continue
            }
            if best.map({ found.size < $0.size }) ?? true {
                best = found
            }
        }
        return best.map { ($0.wrong, $0.right) }
    }

    private static func window(deleted: [Character], retyped: [Character], before: Character?, requiresSharedEnding: Bool) -> (wrong: String, right: String, size: Int)? {
        let prefix = zip(deleted, retyped).prefix(while: ==).count
        let suffix = zip(deleted.dropFirst(prefix).reversed(), retyped.dropFirst(prefix).reversed()).prefix(while: ==).count
        let wrong = deleted[prefix ..< deleted.count - suffix]
        let right = retyped[prefix ..< retyped.count - suffix]
        guard wrong != right, suffix > 0 || !requiresSharedEnding, wrong.count <= maxEditLength, right.count <= maxEditLength,
              let left = prefix > 0 ? deleted[prefix - 1] : before else {
            return nil
        }
        let following = suffix > 0 ? String(deleted[deleted.count - suffix]) : ""
        let wrongWindow = String(left) + String(wrong) + following
        let rightWindow = String(left) + String(right) + following
        guard wrongWindow.count >= 2 else {
            return nil
        }
        return (wrongWindow, rightWindow, wrong.count + right.count)
    }
}
