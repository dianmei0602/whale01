import Foundation

/// 串行化助手共享状态；忙时允许少量请求排队，队列满时明确拒绝。
@MainActor
final class AssistantTurnGate {
    private struct Waiter {
        let id: UUID
        let continuation: CheckedContinuation<Bool, Never>
    }

    private let maxWaiting: Int
    private var isLocked = false
    private var waiters: [Waiter] = []

    var isBusy: Bool { isLocked }
    var waitingCount: Int { waiters.count }

    init(maxWaiting: Int) {
        self.maxWaiting = max(0, maxWaiting)
    }

    func acquire() async -> Bool {
        if !isLocked {
            isLocked = true
            return true
        }
        guard waiters.count < maxWaiting else { return false }

        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                waiters.append(Waiter(id: id, continuation: continuation))
                if Task.isCancelled {
                    cancelWaiter(id)
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancelWaiter(id)
            }
        }
    }

    func release() {
        guard isLocked else { return }
        guard !waiters.isEmpty else {
            isLocked = false
            return
        }
        waiters.removeFirst().continuation.resume(returning: true)
    }

    private func cancelWaiter(_ id: UUID) {
        guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
        waiters.remove(at: index).continuation.resume(returning: false)
    }
}
