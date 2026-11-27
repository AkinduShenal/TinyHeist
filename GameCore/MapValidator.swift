import Foundation

public enum MapValidator {
    public static func validate(_ map: MuseumMap, mission: MissionDefinition) throws {
        func require(_ condition: Bool, _ message: String) throws {
            if !condition { throw ContentError.invalid(message) }
        }
        try require(map.width > 2 && map.width <= 128 && map.height > 2 && map.height <= 128, "Map dimensions must be 3…128.")
        try require(map.tiles.count == map.height && map.tiles.allSatisfy { $0.count == map.width }, "Map rows must match declared dimensions.")
        try require(map.tiles.allSatisfy { $0.allSatisfy { $0 == "#" || $0 == "." } }, "Unknown tile symbol.")
        try require(map.isFloor(map.spawn) && map.isFloor(map.exit), "Spawn and exit must be floor cells.")
        try require(mission.mapId == map.id, "Mission references a different map.")
        try require(mission.timeLimitSeconds > 0 && mission.timeLimitSeconds <= 3600 && mission.maxCaptureStrikes > 0, "Invalid mission limits.")
        try require(mission.lootQuota > 0 && mission.bonusQuota >= mission.lootQuota, "Invalid quotas.")
        let ids = map.relics.map(\.id) + map.sentinels.map(\.id)
        try require(Set(ids).count == ids.count && ids.allSatisfy { !$0.isEmpty }, "Entity IDs must be unique and nonempty.")
        try require(map.relics.allSatisfy { $0.value > 0 && $0.value <= 1_000_000 && map.isFloor($0.cell) }, "Invalid relic value or location.")
        try require(Set(map.relics.map(\.cell)).count == map.relics.count, "Relics cannot overlap.")
        let reachable = Navigation.reachable(from: map.spawn, in: map)
        try require(reachable.contains(map.exit), "Exit is unreachable.")
        try require(map.relics.allSatisfy { reachable.contains($0.cell) }, "A relic is unreachable.")
        try require(map.relics.reduce(0) { $0 + $1.value } >= mission.bonusQuota, "Loot cannot satisfy mission quotas.")
        try require(map.sentinels.allSatisfy { !$0.patrol.isEmpty && $0.patrol.allSatisfy { map.isFloor($0) && reachable.contains($0) } }, "Invalid sentinel patrol.")
        try require((map.rooms ?? []).allSatisfy { $0.x > 0 && $0.y > 0 && $0.width > 0 && $0.height > 0 && $0.x + $0.width < map.width && $0.y + $0.height < map.height && ["marble", "wood"].contains($0.style) }, "Invalid room bounds or floor style.")
        let fixtures = map.fixtures ?? []
        try require(Set(fixtures.map(\.cell)).count == fixtures.count && fixtures.allSatisfy {
            $0.x > 0 && $0.y > 0 && $0.x < map.width - 1 && $0.y < map.height - 1 && !map.isFloor($0.cell) && ["display", "bench", "plant", "shelf"].contains($0.kind)
        }, "Furniture must occupy unique solid interior cells.")
        if let mechanics = map.mechanics {
            let tasks = mechanics.tasks
            let passageCells = mechanics.passages.flatMap { [$0.a, $0.b] }
            let markerCells = tasks.map(\.cell) + passageCells
            let markerIDs = tasks.map(\.id) + mechanics.passages.map(\.id)
            try require(tasks.count <= 12 && mechanics.passages.count <= 8 && mechanics.sabotages.count <= 12, "Too many mission systems.")
            try require(!mechanics.tasksRequired || !tasks.isEmpty, "A required task list cannot be empty.")
            try require(Set(markerIDs).count == markerIDs.count && markerIDs.allSatisfy { !$0.isEmpty && !$0.hasPrefix("__") }, "Invalid mission-system identifiers.")
            try require(Set(markerCells).count == markerCells.count && markerCells.allSatisfy { reachable.contains($0) && map.isFloor($0) && $0 != map.exit && $0 != map.spawn && !map.relics.map(\.cell).contains($0) }, "Task and passage markers must occupy distinct reachable floor cells.")
            for task in tasks {
                try require(!task.title.isEmpty && task.title.count <= 60, "Invalid task title.")
                switch task.kind {
                case .sequence: try require((2...5).contains(task.solution.count) && task.solution.allSatisfy { (0..<4).contains($0) }, "Invalid symbol sequence.")
                case .switches: try require(task.solution.count == 4 && task.solution.allSatisfy { $0 == 0 || $0 == 1 } && task.solution.contains(1), "Invalid switch pattern.")
                case .dial: try require(task.solution.count == 1 && (1...3).contains(task.solution[0]), "Invalid dial target.")
                }
            }
            for event in mechanics.sabotages {
                try require(event.atSecond > 0 && event.atSecond < mission.timeLimitSeconds && (3...45).contains(event.duration) && reachable.contains(event.console) && map.isFloor(event.console) && !markerCells.contains(event.console) && !map.relics.map(\.cell).contains(event.console) && event.console != map.spawn && event.console != map.exit, "Invalid sabotage or repair console.")
            }
        }
    }
}

/// Breadth-first grid paths are sufficient for the small M1 map; no render/framework dependency.
public enum Navigation {
    public static func reachable(from start: Cell, in map: MuseumMap) -> Set<Cell> {
        var seen: Set<Cell> = [start]
        var queue = [start]
        var head = 0
        while head < queue.count {
            let current = queue[head]; head += 1
            for next in current.neighbors where map.isFloor(next) && seen.insert(next).inserted { queue.append(next) }
        }
        return seen
    }

    public static func path(from start: Cell, to goal: Cell, in map: MuseumMap) -> [Cell] {
        guard map.isFloor(start), map.isFloor(goal), start != goal else { return [] }
        var parents: [Cell: Cell] = [:]
        var seen: Set<Cell> = [start]
        var queue = [start]
        var head = 0
        while head < queue.count {
            let current = queue[head]; head += 1
            for next in current.neighbors where map.isFloor(next) && seen.insert(next).inserted {
                parents[next] = current
                if next == goal {
                    var result = [goal]
                    var cursor = goal
                    while let parent = parents[cursor], parent != start { result.append(parent); cursor = parent }
                    return result.reversed()
                }
                queue.append(next)
            }
        }
        return []
    }
}
