import Foundation

public enum OnlineProtocol {
    public static let version = 1
    public static let contentRevision = "tinyheist-five-maps-1"
}
public struct OnlineMember: Codable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var operative: Operative
    public var ready: Bool
    public var connected: Bool
    public init(id: String, name: String, operative: Operative, ready: Bool = false, connected: Bool = true) {
        self.id = id; self.name = name; self.operative = operative; self.ready = ready; self.connected = connected
    }
}
public struct OnlineRoom: Codable, Sendable {
    public var code: String
    public var hostID: String
    public var mapID: String
    public var phase: String
    public var members: [OnlineMember]
    public var countdown: Int?
}
public struct CooperativePlayerSnapshot: Codable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var operative: Operative
    public var state: GameState
}
public struct CooperativeEvent: Codable, Identifiable, Sendable {
    public var id: Int
    public var playerID: String?
    public var event: GameEvent
}
public struct CooperativeSnapshot: Codable, Sendable {
    public var world: GameState
    public var players: [CooperativePlayerSnapshot]
    public var guardTargets: [String: String]
    public var events: [CooperativeEvent]
}
public struct OnlineMessage: Codable, Sendable {
    public var v = OnlineProtocol.version
    public var type: String
    public var revision: String? = OnlineProtocol.contentRevision
    public var name: String?
    public var operative: Operative?
    public var roomCode: String?
    public var playerID: String?
    public var token: String?
    public var mapID: String?
    public var ready: Bool?
    public var seq: Int?
    public var input: PlayerInput?
    public var room: OnlineRoom?
    public var snapshot: CooperativeSnapshot?
    public var message: String?
    public init(type: String) { self.type = type }
}
