@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@MainActor
private func typed(_ keys: String) -> String {
    typedAndShown(keys).reading
}

@MainActor
private func typedAndShown(_ keys: String) -> (reading: String, shown: String) {
    let manager = SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("NumberPunctuationTests-\(UUID().uuidString)", isDirectory: true),
        containerURL: nil,
        context: SegmentsManager.Context(useZenzai: false)
    )
    for key in keys {
        let piece: InputPiece = key.isNumber
            ? .character(key)
            : .key(intention: key == "," ? "、" : key == "." ? "。" : nil, input: key, modifiers: [])
        manager.insertAtCursorPosition(pieces: [piece], inputStyle: .mapped(id: .defaultRomanToKana))
    }
    return (manager.convertTarget, manager.getCurrentMarkedText(inputState: .composing).map(\.content).joined())
}

@MainActor
@Test func punctuationAfterDigitsStaysAsTyped() {
    #expect(typed("3.14") == "3.14")
    #expect(typed("1,000") == "1,000")
    #expect(typed("ver2.0.1") == "ゔぇr2.0.1")
    #expect(typedAndShown("3.14").shown.contains("3.14"))
    #expect(typedAndShown("1,000").shown.contains("1,000"))
}

@MainActor
@Test func punctuationAfterKanaIsJapanese() {
    #expect(typed("hai.") == "はい。")
    #expect(typed("sou,") == "そう、")
}
