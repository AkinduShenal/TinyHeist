import Foundation

public struct RelicDefinition: Codable, Equatable, Sendable {
    public var id: String
    public var x: Int
    public var y: Int
    public var value: Int
    public var cell: Cell { Cell(x: x, y: y) }
}

public struct SentinelDefinition: Codable, Sendable {
    public var id: String
    public var patrol: [Cell]
}

public struct RoomDefinition: Codable, Sendable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int
    public var name: String
    public var style: String
    public func contains(_ cell: Cell) -> Bool {
        cell.x >= x && cell.y >= y && cell.x < x + width && cell.y < y + height
    }
}

public struct FixtureDefinition: Codable, Sendable {
    public var kind: String
    public var x: Int
    public var y: Int
    public var cell: Cell { Cell(x: x, y: y) }
}

public struct MuseumMap: Codable, Sendable {
    public var id: String
    public var name: String
    public var width: Int
    public var height: Int
    public var tiles: [String]
    public var spawn: Cell
    public var exit: Cell
    public var relics: [RelicDefinition]
    public var sentinels: [SentinelDefinition]
    public var rooms: [RoomDefinition]?
    public var fixtures: [FixtureDefinition]?
    public var mechanics: MissionMechanics? = nil

    public func isFloor(_ cell: Cell) -> Bool {
        guard cell.x >= 0, cell.y >= 0, cell.y < tiles.count else { return false }
        let row = tiles[cell.y].utf8
        return cell.x < row.count && row[row.index(row.startIndex, offsetBy: cell.x)] == 46
    }
}

public struct MissionDefinition: Codable, Sendable {
    public var id: String
    public var mapId: String
    public var timeLimitSeconds: Int
    public var lootQuota: Int
    public var bonusQuota: Int
    public var maxCaptureStrikes: Int
    public var seed: UInt64
}

public struct CharacterDefinition: Codable, Sendable {
    public var id: String
    public var role: String
    public var walkTilesPerSecond: Double
    public var sneakTilesPerSecond: Double?
    public var ability: String?
    public var visionDegrees: Double?
    public var visionRangeTiles: Double?
}

public struct GameConfiguration: Sendable {
    public var walkSpeed: Double = 3
    public var sneakSpeed: Double = 1.5
    public var dashSpeed: Double = 5
    public var dashDurationTicks: Int = 12
    public var dashCooldownTicks: Int = 150
    public var guardSpeed: Double = 2
    public var guardChaseSpeed: Double = 2.6
    public var guardSearchTicks: Int = 90
    public var walkNoiseRadius: Double = 2.5
    public var dashNoiseRadius: Double = 6
    public var visionDegrees: Double = 75
    public var visionRange: Double = 4
    public var captureExposure: Double = 0.6
    public var captureRange: Double = 0.65
    public var interactionDuration: Double = 0.4
    public var interactionRange: Double = 0.6
    public var playerRadius: Double = 0.22
    public init() {}
}

public struct GameContent: Sendable {
    public var map: MuseumMap
    public var mission: MissionDefinition
    public var configuration: GameConfiguration

    public static func load(missionID: String = "mission_01", bundle: Bundle = .main) throws -> GameContent {
        guard let resources = bundle.resourceURL else { throw ContentError.invalid("Game resources are missing.") }
        return try load(directory: resources.appendingPathComponent("GameData"), missionID: missionID)
    }

    public static func load(directory: URL, missionID: String) throws -> GameContent {
        func decode<T: Decodable>(_ type: T.Type, name: String, folder: String) throws -> T {
            guard !name.isEmpty, name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }) else { throw ContentError.invalid("Invalid resource identifier.") }
            let url = directory.appendingPathComponent(folder).appendingPathComponent(name + ".json")
            return try JSONDecoder().decode(type, from: Data(contentsOf: url))
        }
        let mission = try decode(MissionDefinition.self, name: missionID, folder: "missions")
        guard mission.id == missionID else { throw ContentError.invalid("Mission identifier does not match its resource.") }
        let map = try decode(MuseumMap.self, name: mission.mapId, folder: "maps")
        let characters = try decode([CharacterDefinition].self, name: "characters", folder: "characters")
        guard let runner = characters.first(where: { $0.id == "runner" }),
              let guardType = characters.first(where: { $0.id == "sentinel" }),
              runner.walkTilesPerSecond.isFinite, runner.walkTilesPerSecond > 0,
              guardType.walkTilesPerSecond.isFinite, guardType.walkTilesPerSecond > 0,
              let degrees = guardType.visionDegrees, degrees > 0, degrees <= 360,
              let range = guardType.visionRangeTiles, range.isFinite, range > 0 else {
            throw ContentError.invalid("Character tuning is missing or invalid.")
        }
        var configuration = GameConfiguration()
        configuration.walkSpeed = runner.walkTilesPerSecond
        if let sneak = runner.sneakTilesPerSecond, sneak.isFinite, sneak > 0, sneak <= runner.walkTilesPerSecond {
            configuration.sneakSpeed = sneak
        }
        configuration.guardSpeed = guardType.walkTilesPerSecond
        configuration.visionDegrees = degrees
        configuration.visionRange = range
        try MapValidator.validate(map, mission: mission)
        return GameContent(map: map, mission: mission, configuration: configuration)
    }
}

public enum ContentError: Error, LocalizedError, Equatable {
    case invalid(String)
    public var errorDescription: String? {
        switch self { case .invalid(let message): return message }
    }
}
