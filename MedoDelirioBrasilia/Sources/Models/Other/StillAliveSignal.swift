import Foundation

struct StillAliveSignal: Hashable, Codable {

    var installId: String
    var modelName: String
    var systemName: String
    var systemVersion: String
    var isiOSAppOnMac: Bool
    var appVersion: String
    var currentTimeZone: String
    var dateTime: String
    /// How we know how many people turned "Enviar dados de uso" off without sending an event
    /// after they did: this signal goes out either way, and Settings says so.
    var isUsageDataEnabled: Bool
}
