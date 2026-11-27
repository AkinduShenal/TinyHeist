import Foundation

public struct CampaignLevel: Identifiable, Sendable {
    public var content: GameContent
    public var subtitle: String
    public var id: String { content.mission.id }
}

public struct Campaign: Sendable {
    public let levels: [CampaignLevel]

    public static func load(bundle: Bundle = .main) throws -> Campaign {
        guard let resources = bundle.resourceURL else { throw ContentError.invalid("Game resources are missing.") }
        return try load(directory: resources.appendingPathComponent("GameData"))
    }

    public static func load(directory: URL) throws -> Campaign {
        struct Entry: Decodable { var missionId: String; var subtitle: String }
        let entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: directory.appendingPathComponent("campaign.json")))
        guard !entries.isEmpty, entries.count <= 20, Set(entries.map(\.missionId)).count == entries.count else {
            throw ContentError.invalid("Campaign must contain distinct playable missions.")
        }
        return Campaign(levels: try entries.map {
            CampaignLevel(content: try GameContent.load(directory: directory, missionID: $0.missionId), subtitle: $0.subtitle)
        })
    }

    public func next(after missionID: String) -> CampaignLevel? {
        guard let index = levels.firstIndex(where: { $0.id == missionID }), levels.indices.contains(index + 1) else { return nil }
        return levels[index + 1]
    }

    public func randomLevel(using random: inout SeededRandom, avoiding previousID: String? = nil) -> CampaignLevel? {
        let alternatives = levels.filter { $0.id != previousID }
        let pool = alternatives.isEmpty ? levels : alternatives
        guard !pool.isEmpty else { return nil }
        return pool[Int(random.unit() * Double(pool.count))]
    }
}

public struct MissionRecord: Codable, Equatable, Sendable {
    public var score: Int
    public var stars: Int
}

/// Completion belongs to a mission, so a replay cannot unlock unrelated levels or erase a best.
public struct CampaignProgress: Codable, Equatable, Sendable {
    public var totalStars: Int { records.values.reduce(0) { $0 + min(3, max(0, $1.stars)) } }
    public private(set) var records: [String: MissionRecord]
    public init(records: [String: MissionRecord] = [:]) { self.records = records }

    public mutating func record(_ state: GameState, missionID: String) {
        guard state.outcome == .escaped, !missionID.isEmpty else { return }
        let previous = records[missionID]
        records[missionID] = MissionRecord(score: max(previous?.score ?? 0, state.score), stars: max(previous?.stars ?? 0, min(3, state.stars)))
    }

    public func isUnlocked(_ missionID: String, in campaign: Campaign) -> Bool {
        // Map choice is open; earned stars still gate operatives.
        campaign.levels.contains { $0.id == missionID }
    }
}
