import Testing
@testable import MedoDelirio

struct PushNotificationTypeTests {

    @Test
    func eachPushHasItsDestination() {
        #expect(PushNotificationType.newEpisode.destination(userInfo: [:]) == .episodes)
        #expect(PushNotificationType.weeklyTopReactions.destination(userInfo: [:]) == .reactions)
        #expect(PushNotificationType.contentUpdate.destination(userInfo: [:]) == nil)
    }

    @Test
    func weeklySoundsPushOpensTheRankingItIsAbout() {
        let push = PushNotificationType.weeklyTopSounds
        #expect(push.destination(userInfo: ["metric": "plays"]) == .weeklySounds(.plays))
        #expect(push.destination(userInfo: [:]) == .weeklySounds(.shares))
        #expect(push.destination(userInfo: ["metric": "likes"]) == .weeklySounds(.shares))
        #expect(push.destination(userInfo: ["metric": 1]) == .weeklySounds(.shares))
    }

    @Test @MainActor
    func pendingDestinationIsTakenOnce() {
        PendingPushDestination.set(.weeklySounds(.plays))
        #expect(PendingPushDestination.take() == .weeklySounds(.plays))
        #expect(PendingPushDestination.take() == nil)
    }
}
