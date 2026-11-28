@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@MainActor
private func makeSelectingManager(_ reading: String = "きょうはいいてんきですね") -> SegmentsManager {
    let manager = SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("SegmentsManagerClauseNavigationTests-\(UUID().uuidString)", isDirectory: true),
        containerURL: nil,
        context: .init(useZenzai: false)
    )
    manager.insertAtCursorPosition(reading, inputStyle: .direct)
    manager.update(requestRichCandidates: false)
    manager.requestSelectingRow(0)
    return manager
}

@MainActor
private func shown(_ manager: SegmentsManager) -> [SegmentsManager.MarkedText.Element] {
    Array(manager.getCurrentMarkedText(inputState: .selecting)).filter { !$0.content.isEmpty }
}

@MainActor
private func refresh(_ manager: SegmentsManager) {
    _ = manager.getCurrentCandidateWindow(inputState: .selecting)
}

@MainActor
private func moveToLastClause(_ manager: SegmentsManager) -> Int {
    var moves = 0
    while moves < 20 {
        let before = shown(manager)
        manager.moveClauseFocus(1)
        refresh(manager)
        if shown(manager) == before {
            break
        }
        moves += 1
    }
    return moves
}

@Test func arrowKeysMoveClauseFocusInsteadOfCommitting() {
    for (direction, keyCode, count) in [(UserAction.NavigationDirection.right, UInt16(124), 1), (.left, 123, -1)] {
        let (action, callback) = InputState.selecting.event(
            eventCore: KeyEventCore(modifierFlags: [], characters: nil, charactersIgnoringModifiers: nil, keyCode: keyCode),
            userAction: .navigation(direction),
            inputLanguage: .japanese,
            liveConversionEnabled: true,
            enableDebugWindow: false,
            enableSuggestion: false
        )
        guard case .moveClauseFocus(count) = action, case .fallthrough = callback else {
            Issue.record("Unexpected \(action), \(callback) for \(direction)")
            continue
        }
    }
}

@MainActor
@Test func movingRightKeepsEarlierClausesUnfixedAndLeftComesBack() {
    let manager = makeSelectingManager()
    let first = shown(manager)
    #expect(first.first?.focus == .focused)

    manager.moveClauseFocus(1)
    refresh(manager)
    let second = shown(manager)
    #expect(!manager.isEmpty)
    #expect(manager.hasClauseNavigation)
    #expect(second.first?.focus == .unfocused)
    #expect(second.first?.content == first.first?.content)
    #expect(second.contains { $0.focus == .focused })

    manager.moveClauseFocus(-1)
    refresh(manager)
    #expect(shown(manager).first == first.first)
    #expect(manager.focusedClauseOffset == 0)
    #expect(manager.convertTarget.hasPrefix("きょう"))
}

@MainActor
@Test func candidateChosenInLaterClauseSurvivesGoingBack() throws {
    let manager = makeSelectingManager()
    manager.moveClauseFocus(1)
    refresh(manager)
    let reading = manager.convertTarget
    let baseline = try #require(shown(manager).first { $0.focus == .focused }?.content)
    var chosen = baseline
    for row in 1..<30 {
        manager.requestSelectingRow(row)
        let candidate = shown(manager).first { $0.focus == .focused }?.content
        if let candidate, candidate != baseline, candidate.count == baseline.count {
            chosen = candidate
            break
        }
    }
    let joined = shown(manager).map(\.content).joined()

    manager.moveClauseFocus(-1)
    refresh(manager)
    #expect(shown(manager).map(\.content).joined() == joined)

    manager.moveClauseFocus(1)
    refresh(manager)
    #expect(manager.convertTarget == reading)
    #expect(shown(manager).first { $0.focus == .focused }?.content == chosen)
}

@MainActor
@Test func rightOnLastClauseAndLeftOnFirstClauseDoNothing() {
    let manager = makeSelectingManager()
    let start = shown(manager)
    manager.moveClauseFocus(-1)
    refresh(manager)
    #expect(shown(manager) == start)

    let moves = moveToLastClause(manager)
    #expect(moves >= 1)
    #expect(!manager.isEmpty)
    #expect(shown(manager).last?.focus == .focused)
}

@MainActor
@Test func commitAfterMovingInsertsWholeTextAndRecordsReading() {
    let reading = "きょうはいいてんきですね"
    let manager = makeSelectingManager(reading)
    manager.moveClauseFocus(1)
    refresh(manager)
    let expected = shown(manager).map(\.content).joined()

    let text = manager.commitMarkedText(inputState: .selecting)
    #expect(text == expected)
    #expect(manager.isEmpty)
    #expect(!manager.hasClauseNavigation)
    #expect(manager.lastCommit?.reading == reading)
    #expect(manager.lastCommit?.text == expected)
}

@MainActor
@Test func backspaceAfterMovingReturnsToWholeReading() {
    let manager = makeSelectingManager("きょうはいいてんきですね")
    manager.moveClauseFocus(1)
    refresh(manager)
    manager.deleteBackwardFromCursorPosition()
    #expect(manager.convertTarget == "きょうはいいてんきです")
    #expect(!manager.hasClauseNavigation)
}

@MainActor
@Test func cancelAfterMovingReturnsToWholeReading() {
    let reading = "きょうはいいてんきですね"
    let manager = makeSelectingManager(reading)
    manager.moveClauseFocus(1)
    refresh(manager)
    manager.cancelClauseNavigation()
    #expect(manager.convertTarget == reading)
    #expect(!manager.hasClauseNavigation)
}

@MainActor
@Test func submitWithoutNavigationStillCommitsOnlyFocusedClause() {
    let manager = makeSelectingManager()
    #expect(manager.commitClausesBeforeFocus() == nil)
    manager.moveClauseFocus(1)
    refresh(manager)
    let committed = manager.commitClausesBeforeFocus()
    #expect(committed?.isEmpty == false)
    #expect(!manager.hasClauseNavigation)
}
