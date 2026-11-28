@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@MainActor
private func makeManager(_ entries: [Config.UserDictionaryEntry]) -> SegmentsManager {
    var context = SegmentsManager.Context(useZenzai: false)
    context.dictionaryEntries = entries
    return SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("SegmentsManagerDictionaryPredictionTests-\(UUID().uuidString)", isDirectory: true),
        containerURL: nil,
        context: context
    )
}

private let entries: [Config.UserDictionaryEntry] = [
    .init(word: "東京都千代田区1-1", reading: "じゅうしょ"),
    .init(word: "090-0000-0000", reading: "でんわ"),
    .init(word: "test@example.com", reading: "mail")
]

@MainActor
@Test func firstKanaShowsDictionaryWordWithoutChangingLiveText() {
    let manager = makeManager(entries)
    manager.insertAtCursorPosition("de", inputStyle: .roman2kana)
    #expect(manager.dictionaryPredictions.map(\.text) == ["090-0000-0000"])
    #expect(!manager.getCurrentMarkedText(inputState: .composing).map(\.content).joined().contains("090"))
    #expect(manager.requestPredictionCandidates().isEmpty)
}

@MainActor
@Test func noMatchShowsNothing() {
    let manager = makeManager(entries)
    manager.insertAtCursorPosition("ka", inputStyle: .roman2kana)
    #expect(manager.dictionaryPredictions.isEmpty)
}

@MainActor
@Test func asciiReadingMatchesTypedKeys() {
    let manager = makeManager(entries)
    manager.insertAtCursorPosition("ma", inputStyle: .roman2kana)
    #expect(manager.dictionaryPredictions.map(\.text) == ["test@example.com"])
}

@MainActor
@Test func firstSelectionPicksDictionaryWordThenRegularCandidates() {
    let manager = makeManager(entries)
    manager.insertAtCursorPosition("juu", inputStyle: .roman2kana)
    let shown = manager.getCurrentMarkedText(inputState: .composing).map(\.content).joined()
    manager.insertCompositionSeparator(inputStyle: .roman2kana, skipUpdate: true)
    manager.update(requestRichCandidates: false)
    manager.enterCandidateSelection(liveText: shown)
    _ = manager.getCurrentCandidateWindow(inputState: .selecting)
    #expect(manager.selectedCandidate?.text == "東京都千代田区1-1")

    manager.requestSelectingNextCandidate()
    #expect(manager.selectedCandidate?.text != "東京都千代田区1-1")
    #expect(manager.selectedCandidate?.text.isEmpty == false)
}

@MainActor
@Test func committingDictionaryWordClearsWholeInput() {
    let manager = makeManager(entries)
    manager.insertAtCursorPosition("juu", inputStyle: .roman2kana)
    manager.insertCompositionSeparator(inputStyle: .roman2kana, skipUpdate: true)
    manager.update(requestRichCandidates: false)
    manager.requestSelectingRow(0)
    let candidate = manager.selectedCandidate!
    #expect(candidate.text == "東京都千代田区1-1")
    manager.prefixCandidateCommited(candidate, leftSideContext: "")
    #expect(manager.isEmpty)
    #expect(manager.lastCommit?.text == "東京都千代田区1-1")
}

@MainActor
@Test func clauseNavigationDoesNotOfferDictionaryWordsForTheRemainder() {
    let manager = makeManager([.init(word: "天気予報", reading: "てんき")])
    manager.insertAtCursorPosition("きょうはいいてんきですね", inputStyle: .roman2kana)
    manager.update(requestRichCandidates: false)
    manager.requestSelectingRow(0)
    for _ in 0..<3 {
        manager.moveClauseFocus(1)
        _ = manager.getCurrentCandidateWindow(inputState: .selecting)
    }
    #expect(manager.dictionaryPredictions.isEmpty)
}

@MainActor
@Test func typoCorrectionAfterPauseNeedsItsModel() {
    let manager = makeManager([])
    manager.insertAtCursorPosition("ありがとうございます", inputStyle: .direct)
    #expect(!manager.correctTypoAfterPause())
    #expect(manager.requestTypoCorrectionPredictionCandidates().isEmpty)
}
