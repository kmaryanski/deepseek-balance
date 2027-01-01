import Testing
@testable import DeepSeekBalanceCore

@Suite struct AlertLatchTests {
    @Test func alertsOnceWhileBelow() {
        var latch = AlertLatch()
        let first = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(first)
        latch.markNotified()
        let afterMark1 = latch.shouldNotify(below: true, notificationsEnabled: true)
        let afterMark2 = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(!afterMark1)
        #expect(!afterMark2)
        #expect(latch.notifiedThisEpisode)
    }

    @Test func recoveryReArmsAndDoesNotNotify() {
        var latch = AlertLatch()
        let first = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(first)
        latch.markNotified()
        // Balance climbs back to or above the threshold: re-arm, no notification.
        let recovered = latch.shouldNotify(below: false, notificationsEnabled: true)
        #expect(!recovered)
        #expect(!latch.notifiedThisEpisode)
        // Dropping below again is a new episode and alerts.
        let secondDrop = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(secondDrop)
    }

    @Test func disabledNotificationsStaySilentThenAlertWhenEnabled() {
        var latch = AlertLatch()
        // Crossing below while notifications are off: nothing is sent and the episode is not marked.
        let whileDisabled = latch.shouldNotify(below: true, notificationsEnabled: false)
        #expect(!whileDisabled)
        #expect(!latch.notifiedThisEpisode)
        // Turning notifications on while still below alerts once.
        let afterEnabling = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(afterEnabling)
        latch.markNotified()
        let again = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(!again)
    }

    @Test func turnOffAndOnWhileStillBelowDoesNotRepeat() {
        var latch = AlertLatch()
        let first = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(first)
        latch.markNotified()
        // Toggle off: no post, and the episode stays marked.
        let whileOff = latch.shouldNotify(below: true, notificationsEnabled: false)
        #expect(!whileOff)
        #expect(latch.notifiedThisEpisode)
        // Toggle back on in the same episode: still nothing.
        let afterBackOn = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(!afterBackOn)
    }

    @Test func raisingThresholdAboveBalanceStartsAnEpisode() {
        var latch = AlertLatch()
        // Healthy at a $10 threshold.
        let healthy = latch.shouldNotify(below: false, notificationsEnabled: true)
        #expect(!healthy)
        // User raises the threshold above the balance: now below, first notification.
        let afterRaising = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(afterRaising)
        latch.markNotified()
        let next = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(!next)
    }

    @Test func loweringThresholdReArms() {
        var latch = AlertLatch()
        let first = latch.shouldNotify(below: true, notificationsEnabled: true)
        #expect(first)
        latch.markNotified()
        // Threshold lowered below the balance: no longer below, latch re-arms silently.
        let afterLowering = latch.shouldNotify(below: false, notificationsEnabled: true)
        #expect(!afterLowering)
        #expect(!latch.notifiedThisEpisode)
    }
}
