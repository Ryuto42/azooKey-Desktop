@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@MainActor
private func makeManager(directory: URL) -> SegmentsManager {
    var context = SegmentsManager.Context(useZenzai: false)
    context.learningType = .inputAndOutput
    return SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: directory,
        containerURL: nil,
        context: context
    )
}

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("SegmentsManagerReconversionTests-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor
private func commitCandidate(_ manager: SegmentsManager, reading: String, text: String) throws {
    manager.insertAtCursorPosition(reading, inputStyle: .direct)
    manager.update(requestRichCandidates: true)
    manager.requestSelectingRow(0)
    while manager.selectedCandidate?.text != text {
        let previous = manager.selectedCandidate?.text
        manager.requestSelectingNextCandidate()
        try #require(manager.selectedCandidate?.text != previous, "候補に\(text)がない")
    }
    manager.prefixCandidateCommited(try #require(manager.selectedCandidate), leftSideContext: "")
}

@Test func readingOfConvertedText() {
    #expect(JapaneseReading.reading(of: "東京都に行く") == "とうきょうとにいく")
    #expect(JapaneseReading.reading(of: "今日は天気です。") == "きょうはてんきです。")
    #expect(JapaneseReading.reading(of: "Googleで検索") == "Googleでけんさく")
}

@MainActor
@Test func committedReadingIsRemembered() throws {
    let manager = makeManager(directory: temporaryDirectory())
    try commitCandidate(manager, reading: "かんじ", text: "漢字")
    #expect(manager.committedReading(of: "漢字") == "かんじ")
    #expect(manager.committedReading(of: "感じ") == nil)
}

@MainActor
@Test func forgettingSelectedCandidateRemovesTheLearnedWord() throws {
    let manager = makeManager(directory: temporaryDirectory())
    try commitCandidate(manager, reading: "こうま", text: "好摩")
    manager.deactivate()
    manager.activate()
    manager.insertAtCursorPosition("こうま", inputStyle: .direct)
    manager.update(requestRichCandidates: false)
    manager.requestSelectingRow(0)
    try #require(manager.selectedCandidate?.text == "好摩", "学習した語が先頭に来ていない")

    manager.forgetMemory()

    manager.requestSelectingRow(0)
    #expect(manager.selectedCandidate?.text != "好摩")
}

@MainActor
@Test func forgettingRemovesWordsLearnedTogether() throws {
    let manager = makeManager(directory: temporaryDirectory())
    let data = [
        DicdataElement(word: "か", ruby: "カ", cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: -20),
        DicdataElement(word: "馬", ruby: "ウマ", cid: CIDData.一般名詞.cid, mid: MIDData.一般.mid, value: -20)
    ]
    let wrong = Candidate(text: "か馬", value: -40, composingCount: .surfaceCount(3), lastMid: MIDData.一般.mid, data: data)
    manager.insertAtCursorPosition("かうま", inputStyle: .direct)
    manager.prefixCandidateCommited(wrong, leftSideContext: "")
    manager.deactivate()
    manager.activate()
    manager.insertAtCursorPosition("かうま", inputStyle: .direct)
    manager.update(requestRichCandidates: false)
    manager.requestSelectingRow(0)
    try #require(manager.selectedCandidate?.text == "か馬", "学習した語が先頭に来ていない")

    manager.forgetMemory()

    manager.requestSelectingRow(0)
    #expect(manager.selectedCandidate?.text != "か馬")
}

@MainActor
@Test func appPreferenceChangesHowTypedLettersConvert() {
    func live(_ bundleIdentifier: String?, _ typed: String) -> String {
        let manager = makeManager(directory: temporaryDirectory())
        manager.setClientApplication(bundleIdentifier: bundleIdentifier)
        manager.insertAtCursorPosition(typed, inputStyle: .roman2kana)
        manager.update(requestRichCandidates: false)
        return manager.getCurrentMarkedText(inputState: .composing).map(\.content).joined()
    }
    #expect(live("com.apple.Terminal", "make") == "make")
    #expect(live(nil, "make") != "make")
    #expect(live("com.apple.Terminal", "kyouhaiitenkidesu") == live(nil, "kyouhaiitenkidesu"))
}
