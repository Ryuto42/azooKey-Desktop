@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@MainActor
@Test func enterAfterResizingASegmentCommitsTheRestAsShown() {
    let manager = SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("SegmentEditCommitTests-\(UUID().uuidString)", isDirectory: true),
        containerURL: nil,
        context: SegmentsManager.Context(useZenzai: false)
    )
    manager.insertAtCursorPosition("きょうはいいてんきですね", inputStyle: .direct)
    manager.update(requestRichCandidates: true)
    manager.requestSelectingRow(0)
    _ = manager.getCurrentCandidateWindow(inputState: .selecting)
    manager.editSegment(count: -2)
    _ = manager.getCurrentCandidateWindow(inputState: .selecting)
    manager.requestSelectingNextCandidate()
    let shown = manager.getCurrentMarkedText(inputState: .selecting).map(\.content).joined()

    let committed = manager.commitMarkedText(inputState: .selecting)

    #expect(committed == shown)
    #expect(committed.hasSuffix("天気ですね"))
    #expect(manager.isEmpty)
}
