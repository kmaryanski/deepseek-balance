import Foundation

/// Decides when a low-balance notification should be attempted (SPEC §4).
///
/// At most one notification per continuous "below threshold" episode. An episode starts when a
/// successful balance evaluation finds `balance < threshold` and ends when one finds
/// `balance >= threshold`. While notifications are disabled nothing is sent and the episode is
/// not marked as notified, so enabling notifications while still below alerts once.
public struct AlertLatch: Equatable, Sendable {
    /// True once a notification has been posted for the current below-threshold episode.
    public private(set) var notifiedThisEpisode: Bool

    public init() {
        notifiedThisEpisode = false
    }

    /// Call on every successful balance evaluation (successful fetch or threshold change).
    /// Returns `true` when a notification should be attempted now.
    /// After the notification has actually been handed to the system, call ``markNotified()``.
    public mutating func shouldNotify(below: Bool, notificationsEnabled: Bool) -> Bool {
        guard below else {
            notifiedThisEpisode = false
            return false
        }
        return notificationsEnabled && !notifiedThisEpisode
    }

    /// Marks the current episode as notified. Call only after the notification was posted.
    public mutating func markNotified() {
        notifiedThisEpisode = true
    }
}
