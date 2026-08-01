/// Shift-drag の開始後は、マウスアップまで同じスナップ操作として扱う。
///
/// CGEvent / NSEvent の modifier や button state は、入力イベントの境界で
/// 一瞬だけ実際の指の状態と食い違うことがある。ゾーン表示まで開始できた操作を
/// live state の再照会だけで中断しないための小さな状態機械。
struct SnapGestureState {
    enum DragUpdate: Equatable {
        case ignored
        case activated
        case continued
    }

    private(set) var isActive = false

    mutating func updateDrag(modifierPressed: Bool, windowMoved: Bool) -> DragUpdate {
        if isActive {
            return .continued
        }

        guard modifierPressed, windowMoved else {
            return .ignored
        }

        isActive = true
        return .activated
    }

    var shouldCommitOnMouseUp: Bool {
        isActive
    }

    mutating func reset() {
        isActive = false
    }
}
