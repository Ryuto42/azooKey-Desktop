import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

public enum CompiledUserDictionaryStore {
    enum BuildError: Error {
        case missingCharIDFile
    }

    public static func directoryURL(memoryDirectoryURL: URL) -> URL {
        memoryDirectoryURL.appendingPathComponent("UserDictionary", isDirectory: true)
    }

    public static func exportCurrentDictionaries(memoryDirectoryURL: URL) throws {
        let entries = Self.currentEntries()
        try Self.rebuild(
            entries: entries.filter { !Self.isShortcut($0) },
            shortcutEntries: entries.filter(Self.isShortcut),
            directoryURL: Self.directoryURL(memoryDirectoryURL: memoryDirectoryURL)
        )
    }

    public static func hasExportedDictionary(memoryDirectoryURL: URL) -> Bool {
        Self.hasCompiledDictionary(at: Self.directoryURL(memoryDirectoryURL: memoryDirectoryURL))
    }

    private static func currentEntries() -> [DicdataElement] {
        let userEntries = Config.UserDictionary().value.items.map { item in
            let ruby = item.reading.toKatakana()
            return DicdataElement(word: item.word, ruby: ruby, cid: CIDData.固有名詞.cid, mid: MIDData.一般.mid, value: -5)
        }
        let systemEntries = Config.SystemUserDictionary().value.items.map { item in
            let ruby = item.reading.toKatakana()
            return DicdataElement(word: item.word, ruby: ruby, cid: CIDData.固有名詞.cid, mid: MIDData.一般.mid, value: -5)
        }
        return userEntries + systemEntries
    }

    /// 短い読みが文の途中に割り込まないよう、入力全体の一致だけで出す
    static func isShortcut(_ entry: DicdataElement) -> Bool {
        entry.ruby.count <= 2 && entry.ruby.count < entry.word.count
    }

    static func hasCompiledDictionary(at directoryURL: URL) -> Bool {
        ["user.louds", "user.loudschars2", "user0.loudstxt3", Self.formatMarkerFileName].allSatisfy {
            FileManager.default.fileExists(atPath: directoryURL.appendingPathComponent($0, isDirectory: false).path)
        }
    }

    /// 以前の形式の辞書を起動時に作り直すための印
    private static let formatMarkerFileName = "format_v2"

    static func rebuild(entries: [DicdataElement], shortcutEntries: [DicdataElement] = [], directoryURL: URL, charIDFileURL: URL? = nil) throws {
        let fileManager = FileManager.default
        let parentURL = directoryURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: parentURL, withIntermediateDirectories: true)

        let temporaryURL = parentURL.appendingPathComponent(
            "\(directoryURL.lastPathComponent).building-\(UUID().uuidString)",
            isDirectory: true
        )
        try fileManager.createDirectory(at: temporaryURL, withIntermediateDirectories: true)

        do {
            try Data().write(to: temporaryURL.appendingPathComponent(Self.formatMarkerFileName, isDirectory: false))
            if !entries.isEmpty || !shortcutEntries.isEmpty {
                guard let charIDFileURL = charIDFileURL ?? Self.defaultCharIDFileURL() else {
                    throw BuildError.missingCharIDFile
                }
                let supportedCharacters = Set(try String(contentsOf: charIDFileURL, encoding: .utf8))
                for (baseName, group) in [("user", entries), ("user_shortcuts", shortcutEntries)] {
                    let indexableEntries = group.filter {
                        !$0.ruby.isEmpty && $0.ruby.allSatisfy(supportedCharacters.contains)
                    }
                    if !indexableEntries.isEmpty {
                        try DictionaryBuilder.exportDictionary(
                            entries: indexableEntries,
                            to: temporaryURL,
                            baseName: baseName,
                            shardByFirstCharacter: false,
                            charIDFileURL: charIDFileURL
                        )
                    }
                }
            }

            if fileManager.fileExists(atPath: directoryURL.path) {
                try fileManager.removeItem(at: directoryURL)
            }
            try fileManager.moveItem(at: temporaryURL, to: directoryURL)
        } catch {
            try? fileManager.removeItem(at: temporaryURL)
            throw error
        }
    }

    static func defaultCharIDFileURL() -> URL? {
        _ = DicdataStore.withDefaultDictionary(preloadDictionary: false)
        let fileManager = FileManager.default
        var resourceURLs = (Bundle.allBundles + Bundle.allFrameworks).compactMap(\.resourceURL)

        if let mainResourceURL = Bundle.main.resourceURL,
           let enumerator = fileManager.enumerator(
            at: mainResourceURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
           ) {
            for case let url as URL in enumerator where url.pathExtension == "bundle" {
                if let bundle = Bundle(url: url), let resourceURL = bundle.resourceURL {
                    resourceURLs.append(resourceURL)
                } else {
                    resourceURLs.append(url.appendingPathComponent("Contents/Resources", isDirectory: true))
                }
            }
        }

        return resourceURLs.lazy
            .map {
                $0.appendingPathComponent("Dictionary/louds/charID.chid", isDirectory: false)
            }
            .first {
                fileManager.fileExists(atPath: $0.path)
            }
    }
}
