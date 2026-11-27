import Foundation

public enum Operative: String, Codable, CaseIterable, Identifiable, Sendable {
    case shade, echo, runner
    public var id: String { rawValue }
    public var name: String { rawValue.capitalized }
    public var requiredStars: Int { switch self { case .shade: return 0; case .echo: return 2; case .runner: return 4 } }
    public var maxDashCharges: Int { self == .runner ? 2 : 1 }
    public var takedownCooldownTicks: Int { self == .shade ? 600 : 750 }
    public var silentTakedown: Bool { self == .shade }
    public var tagline: String {
        switch self {
        case .shade: return "Leave no echo."
        case .echo: return "Be in two places."
        case .runner: return "Make the opening count."
        }
    }
    public var specialty: String {
        switch self {
        case .shade: return "Silent takedown · 20s recharge"
        case .echo: return "Replay hologram · 18s recharge"
        case .runner: return "Two dash charges · smaller loot bag"
        }
    }
    public func isUnlocked(in progress: CampaignProgress) -> Bool { progress.totalStars >= requiredStars }
    public func lootCapacity(for mission: MissionDefinition) -> Int? { self == .runner ? mission.bonusQuota : nil }
}

public struct DecoyState: Codable, Sendable {
    public var position: Vector2
    public var facing: Vector2
    public var trace: [Vector2]
    public var ageTicks: Int = 0
    public var remainingTicks: Int = 120
}

struct GuardClue: Sendable {
    var id: String
    var position: Vector2
    var downedAtTick: Int
}
