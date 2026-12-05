import Foundation

enum DiscoverRefreshPolicy {
    static let automaticRefreshCooldown: TimeInterval = 15

    static func shouldRefresh(
        isAppActive: Bool,
        isDiscoverSelected: Bool,
        lastAutomaticRefreshAt: Date?,
        now: Date
    ) -> Bool {
        guard isAppActive, isDiscoverSelected else { return false }
        guard let lastAutomaticRefreshAt else { return true }
        return now.timeIntervalSince(lastAutomaticRefreshAt) >= automaticRefreshCooldown
    }
}

struct RefreshQueueState {
    private var forceRefreshPending = false

    var pendingForceRefresh: Bool {
        forceRefreshPending
    }

    mutating func request(force: Bool, isLoading: Bool) -> Bool {
        guard isLoading else { return true }
        if force {
            forceRefreshPending = true
        }
        return false
    }

    mutating func finish() -> Bool {
        guard forceRefreshPending else { return false }
        forceRefreshPending = false
        return true
    }
}
