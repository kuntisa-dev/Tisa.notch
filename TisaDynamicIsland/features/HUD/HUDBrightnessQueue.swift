import Foundation

/// Each light has its own queue. Finish a read-modify-write before reading
/// again. Drag positions replace any older work that has not started yet.
@MainActor final class HUDBrightnessQueue {
    private var tail: Task<Void, Never>?
    private var generation = 0
    private var sequence = 0

    func enqueue(replace: Bool = false, _ update: @escaping @MainActor () async -> Void) {
        if replace { generation &+= 1 }
        sequence &+= 1
        tail = Task { [tail, generation, sequence] in
            await tail?.value
            guard self.generation == generation else { return }
            await update()
            if self.sequence == sequence { self.tail = nil }
        }
    }
}
