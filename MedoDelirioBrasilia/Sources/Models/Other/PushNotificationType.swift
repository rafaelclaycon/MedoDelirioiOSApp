import Foundation

enum PushNotificationType: String {

    case newEpisode = "new_episode"
    case weeklyTopSounds = "weekly_top_sounds"
    case weeklyTopReactions = "weekly_top_reactions"
    case contentUpdate = "content_update"

    /// Where a tap goes. `userInfo` tells which ranking a weekly sounds push is about.
    func destination(userInfo: [AnyHashable: Any]) -> PushDestination? {
        switch self {
        case .newEpisode: .episodes
        case .weeklyTopSounds: .weeklySounds(userInfo["metric"] as? String == "plays" ? .plays : .shares)
        case .weeklyTopReactions: .reactions
        case .contentUpdate: nil // Silent push; never user-visible, so never tapped.
        }
    }
}

enum PushDestination: Equatable {

    case episodes
    case reactions
    /// Last week's sounds ranking in Trends.
    case weeklySounds(TrendsMetric)
}

extension Notification.Name {

    static let navigateToTab = Notification.Name("navigateToTab")
    static let didTapPush = Notification.Name("didTapPush")
}

/// Where a tapped push goes, kept until `MainView` takes it. When the tap launches the app,
/// `didTapPush` is posted before `MainView` is there to receive it.
@MainActor
enum PendingPushDestination {

    private static var destination: PushDestination?

    static func set(_ newDestination: PushDestination?) {
        destination = newDestination
    }

    /// Returns the destination only once.
    static func take() -> PushDestination? {
        defer { destination = nil }
        return destination
    }
}

enum NavigateToTabKey {

    static let phoneTab = "phoneTab"
}
