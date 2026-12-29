import Foundation

/// Manages up to 50 undo/redo snapshots (matching Windows 10 MS Paint).
final class HistoryManager {
    private let maxSnapshots: Int
    private var undoStack: [CanvasSnapshot] = []
    private var redoStack: [CanvasSnapshot] = []

    init(maxSnapshots: Int = 50) {
        self.maxSnapshots = maxSnapshots
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    func recordBeforeChange(_ snapshot: CanvasSnapshot) {
        undoStack.append(snapshot)
        if undoStack.count > maxSnapshots {
            undoStack.removeFirst(undoStack.count - maxSnapshots)
        }
        redoStack.removeAll()
    }

    func undo(current: CanvasSnapshot) -> CanvasSnapshot? {
        guard let previous = undoStack.popLast() else { return nil }
        redoStack.append(current)
        return previous
    }

    func redo(current: CanvasSnapshot) -> CanvasSnapshot? {
        guard let next = redoStack.popLast() else { return nil }
        undoStack.append(current)
        return next
    }

    func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
    }
}
