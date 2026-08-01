import XCTest
@testable import PaneGrid

final class SnapGestureStateTests: XCTestCase {
    func testDoesNotActivateBeforeModifierAndWindowMovementAreBothObserved() {
        var state = SnapGestureState()

        XCTAssertEqual(
            state.updateDrag(modifierPressed: false, windowMoved: true),
            .ignored
        )
        XCTAssertEqual(
            state.updateDrag(modifierPressed: true, windowMoved: false),
            .ignored
        )
        XCTAssertFalse(state.isActive)
        XCTAssertFalse(state.shouldCommitOnMouseUp)
    }

    func testActivatesWhenModifiedWindowDragBegins() {
        var state = SnapGestureState()

        XCTAssertEqual(
            state.updateDrag(modifierPressed: true, windowMoved: true),
            .activated
        )
        XCTAssertTrue(state.isActive)
        XCTAssertTrue(state.shouldCommitOnMouseUp)
    }

    func testRemainsActiveWhenLiveModifierSnapshotTemporarilyDrops() {
        var state = SnapGestureState()
        _ = state.updateDrag(modifierPressed: true, windowMoved: true)

        XCTAssertEqual(
            state.updateDrag(modifierPressed: false, windowMoved: false),
            .continued
        )
        XCTAssertTrue(state.shouldCommitOnMouseUp)
    }

    func testResetCancelsTheLatchedGesture() {
        var state = SnapGestureState()
        _ = state.updateDrag(modifierPressed: true, windowMoved: true)

        state.reset()

        XCTAssertFalse(state.isActive)
        XCTAssertFalse(state.shouldCommitOnMouseUp)
    }
}
