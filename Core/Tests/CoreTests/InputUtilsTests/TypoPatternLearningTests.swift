@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("TypoPatternLearningTests-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor
private func makeManager(directory: URL) -> SegmentsManager {
    var context = SegmentsManager.Context(useZenzai: false)
    context.typoCorrection = true
    return SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: directory,
        containerURL: nil,
        context: context
    )
}

@MainActor
private func type(_ manager: SegmentsManager, _ keys: String) {
    for key in keys {
        manager.insertAtCursorPosition(String(key), inputStyle: .roman2kana)
    }
}

@MainActor
private func retype(_ manager: SegmentsManager, wrong: String, deleting count: Int, right: String) {
    type(manager, wrong)
    for _ in 0 ..< count {
        manager.deleteBackwardFromCursorPosition()
    }
    type(manager, right)
    manager.stopComposition()
}

@Test func editKeepsOnlyTheMistakeAndItsNeighbors() {
    let edit = TypoPatternStore.edit(deleted: Array("kimasu"), retyped: Array("kaimasu"), before: "u")
    #expect(edit?.wrong == "ki")
    #expect(edit?.right == "kai")
    #expect(TypoPatternStore.edit(deleted: Array("kimasu"), retyped: Array("kimasu"), before: "u") == nil)
    #expect(TypoPatternStore.edit(deleted: Array("kyou"), retyped: Array("ashita"), before: nil) == nil)
}

@MainActor
@Test func retypingMuchShorterThanWhatWasDeletedIsIgnored() {
    #expect(TypoPatternStore.edit(deleted: Array("kyouhaiitenki"), retyped: Array("a"), before: nil) == nil)
    let manager = makeManager(directory: temporaryDirectory())
    retype(manager, wrong: "kyouhaiitenki", deleting: 8, right: "a")
    manager.insertAtCursorPosition("a", inputStyle: .roman2kana)
    #expect(!manager.commitMarkedText(inputState: .composing).isEmpty)
}

@MainActor
@Test func retypingTeachesTheMistakeThatIsOfferedLater() throws {
    let directory = temporaryDirectory()
    let learner = makeManager(directory: directory)
    retype(learner, wrong: "mukimasu", deleting: 3, right: "kaimasu")
    retype(learner, wrong: "tsukimasu", deleting: 3, right: "kaimasu")

    let manager = makeManager(directory: directory)
    type(manager, "kaishanimukimasu")
    #expect(manager.correctTypoAfterPause())
    let shown = manager.requestTypoCorrectionPredictionCandidates().first?.displayText
    #expect(shown == "会社に向かいます", "\(shown ?? "nil")")
}

@MainActor
@Test func oneRetypeIsNotEnoughToCorrect() {
    let directory = temporaryDirectory()
    let learner = makeManager(directory: directory)
    retype(learner, wrong: "mukimasu", deleting: 3, right: "kaimasu")

    let manager = makeManager(directory: directory)
    type(manager, "kaishanimukimasu")
    #expect(!manager.correctTypoAfterPause())
}
