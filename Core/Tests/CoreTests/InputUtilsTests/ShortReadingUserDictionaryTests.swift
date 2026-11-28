@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

private func entry(_ word: String, _ reading: String) -> DicdataElement {
    DicdataElement(word: word, ruby: reading.toKatakana(), cid: CIDData.固有名詞.cid, mid: MIDData.一般.mid, value: -5)
}

@MainActor
private func makeManager() throws -> SegmentsManager {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("ShortReadingUserDictionaryTests-\(UUID().uuidString)", isDirectory: true)
    let entries = [entry("山田太郎", "や"), entry("太郎", "た"), entry("山田", "やまだ")]
    try CompiledUserDictionaryStore.rebuild(
        entries: entries.filter { !CompiledUserDictionaryStore.isShortcut($0) },
        shortcutEntries: entries.filter(CompiledUserDictionaryStore.isShortcut),
        directoryURL: CompiledUserDictionaryStore.directoryURL(memoryDirectoryURL: directory)
    )
    var context = SegmentsManager.Context(useZenzai: false)
    context.dictionaryEntries = []
    return SegmentsManager(kanaKanjiConverter: .withDefaultDictionary(), applicationDirectoryURL: directory, containerURL: nil, context: context)
}

@MainActor
private func candidates(_ manager: SegmentsManager, _ input: String) -> [String] {
    manager.insertAtCursorPosition(input, inputStyle: .roman2kana)
    manager.insertCompositionSeparator(inputStyle: .roman2kana, skipUpdate: true)
    manager.update(requestRichCandidates: false)
    guard case .selecting(let list, _) = manager.getCurrentCandidateWindow(inputState: .selecting) else {
        return []
    }
    return list.map(\.text)
}

@Test func shortReadingsLongerThanNothingAreShortcutsOnlyWhenShorterThanTheWord() {
    #expect(CompiledUserDictionaryStore.isShortcut(entry("山田太郎", "や")))
    #expect(CompiledUserDictionaryStore.isShortcut(entry("山田太郎", "やま")))
    #expect(!CompiledUserDictionaryStore.isShortcut(entry("花", "はな")))
    #expect(!CompiledUserDictionaryStore.isShortcut(entry("山田", "やまだ")))
}

@MainActor
@Test func shortReadingIsOfferedForTheWholeInput() throws {
    #expect(candidates(try makeManager(), "ya").contains("山田太郎"))
}

@MainActor
@Test func shortReadingDoesNotJoinALongerReading() throws {
    let list = candidates(try makeManager(), "yamada")
    #expect(list.contains("山田"))
    #expect(!list.contains { $0.contains("山田太郎") })
    let sentence = candidates(try makeManager(), "kotoshihatabenai")
    #expect(!sentence.contains { $0.contains("太郎") })
}
