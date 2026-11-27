import Foundation

public enum PuzzleKind: String, Codable, Sendable { case sequence, switches, dial }
public struct TaskDefinition: Codable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var kind: PuzzleKind
    public var cell: Cell
    public var solution: [Int]
}
public struct PassageDefinition: Codable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var a: Cell
    public var b: Cell
}
public enum SabotageKind: String, Codable, Sendable { case blackout, exitSeal }
public struct SabotageDefinition: Codable, Sendable {
    public var kind: SabotageKind
    public var atSecond: Int
    public var duration: Int
    public var console: Cell
}
public struct MissionMechanics: Codable, Sendable {
    public var tasks: [TaskDefinition]
    public var tasksRequired: Bool
    public var passages: [PassageDefinition]
    public var sabotages: [SabotageDefinition]
}
public struct PuzzleCommand: Codable, Equatable, Sendable {
    public var id: String
    public var choice: Int
    public init(id: String, choice: Int) { self.id = id; self.choice = choice }
}
public struct PuzzleProgress: Codable, Sendable {
    public var step = 0
    public var switches: Int = 0
    public var dial: Int = 0
    public var mistakes = 0
    public var completed = false
}
public struct SabotageState: Codable, Sendable {
    public var index: Int
    public var remainingTicks: Int
}
public struct MissionWorldState: Codable, Sendable {
    public var puzzles: [String: PuzzleProgress] = [:]
    public var sabotage: SabotageState?
    public var triggeredSabotages: Set<Int> = []
    public var repair = PuzzleProgress()
    public var repairs = 0
    public var passageCooldownTicks = 0
    public var passagesUsed = 0
    public var completedTasks: Int { puzzles.values.filter(\.completed).count }
}

/// Offline objectives remain authoritative and independent of the rendering/UI clock.
public enum MissionSystems {
    public static func repairTask(state: GameState, content: GameContent) -> TaskDefinition? {
        guard let active = state.world.sabotage, let mechanics = content.map.mechanics,
              mechanics.sabotages.indices.contains(active.index) else { return nil }
        return TaskDefinition(id: "__repair", title: activeKind(state: state, content: content) == .blackout ? "Restore the lights" : "Release the exit seal", kind: .switches,
                              cell: mechanics.sabotages[active.index].console, solution: [1, 0, 1, 1])
    }
    public static func activeKind(state: GameState, content: GameContent) -> SabotageKind? {
        guard let active = state.world.sabotage, let events = content.map.mechanics?.sabotages,
              events.indices.contains(active.index) else { return nil }
        return events[active.index].kind
    }
    public static func nearbyPuzzle(state: GameState, content: GameContent) -> TaskDefinition? {
        guard state.outcome == .playing, state.dashTicksRemaining == 0, state.movement != .dashing else { return nil }
        if let repair = repairTask(state: state, content: content), inReach(repair.cell, state: state, map: content.map) { return repair }
        return content.map.mechanics?.tasks.first { state.world.puzzles[$0.id]?.completed != true && inReach($0.cell, state: state, map: content.map) }
    }
    public static func puzzle(id: String, state: GameState, content: GameContent) -> TaskDefinition? {
        let task = id == "__repair" ? repairTask(state: state, content: content) : content.map.mechanics?.tasks.first { $0.id == id && state.world.puzzles[$0.id]?.completed != true }
        guard let task, state.outcome == .playing, state.dashTicksRemaining == 0, state.movement != .dashing,
              inReach(task.cell, state: state, map: content.map) else { return nil }
        return task
    }
    public static func nearbyPassage(state: GameState, content: GameContent) -> (PassageDefinition, Cell)? {
        guard state.world.passageCooldownTicks == 0, state.dashTicksRemaining == 0, state.movement != .dashing else { return nil }
        for passage in content.map.mechanics?.passages ?? [] {
            if inReach(passage.a, state: state, map: content.map) { return (passage, passage.b) }
            if inReach(passage.b, state: state, map: content.map) { return (passage, passage.a) }
        }
        return nil
    }
    public static func tasksSatisfied(state: GameState, content: GameContent) -> Bool {
        guard let mechanics = content.map.mechanics, mechanics.tasksRequired else { return true }
        return mechanics.tasks.allSatisfy { state.world.puzzles[$0.id]?.completed == true }
    }
    public static func canExtract(state: GameState, content: GameContent) -> Bool {
        state.score >= content.mission.lootQuota && tasksSatisfied(state: state, content: content) && activeKind(state: state, content: content) != .exitSeal
    }
    private static func inReach(_ cell: Cell, state: GameState, map: MuseumMap) -> Bool {
        state.player.distance(to: cell.center) <= 0.8 && Visibility.hasLineOfSight(from: state.player, to: cell.center, map: map)
    }

    /// Returns whether a passage moved the actor, allowing the simulation to reset movement history.
    static func update(state: inout GameState, content: GameContent, input: PlayerInput, passagePressed: Bool, dashActive: Bool, advanceTimers: Bool = true) -> Bool {
        guard let mechanics = content.map.mechanics else { return false }
        state.world.passageCooldownTicks = max(0, state.world.passageCooldownTicks - 1)
        if advanceTimers {
        if var active = state.world.sabotage {
            active.remainingTicks -= 1
            if active.remainingTicks == 0 {
                state.world.sabotage = nil; state.world.repair = PuzzleProgress(); state.events.append(.sabotageEnded)
            } else { state.world.sabotage = active }
        }
        if state.world.sabotage == nil, let index = mechanics.sabotages.indices.first(where: {
            !state.world.triggeredSabotages.contains($0) && state.tick >= mechanics.sabotages[$0].atSecond * 30
        }) {
            state.world.triggeredSabotages.insert(index)
            state.world.sabotage = SabotageState(index: index, remainingTicks: mechanics.sabotages[index].duration * 30)
            state.world.repair = PuzzleProgress(); state.events.append(.sabotageStarted(mechanics.sabotages[index].kind))
        }
        }
        if !dashActive, let command = input.puzzle, let task = puzzle(id: command.id, state: state, content: content) {
            var progress = task.id == "__repair" ? state.world.repair : state.world.puzzles[task.id, default: PuzzleProgress()]
            guard !progress.completed else { return false }
            switch task.kind {
            case .sequence:
                guard (0..<4).contains(command.choice) else { return false }
                if command.choice == task.solution[progress.step] { progress.step += 1 }
                else { progress.step = 0; progress.mistakes += 1 }
                progress.completed = progress.step == task.solution.count
            case .switches:
                guard (0..<4).contains(command.choice) else { return false }
                progress.switches ^= 1 << command.choice
                let target = task.solution.enumerated().reduce(0) { $0 | ($1.element << $1.offset) }
                progress.completed = progress.switches == target
            case .dial:
                guard (0...2).contains(command.choice) else { return false }
                if command.choice == 2 {
                    progress.completed = progress.dial == task.solution[0]
                    if !progress.completed { progress.mistakes += 1 }
                } else { progress.dial = (progress.dial + (command.choice == 0 ? 3 : 1)) % 4 }
            }
            if task.id == "__repair" {
                state.world.repair = progress
                if progress.completed {
                    state.world.sabotage = nil; state.world.repairs += 1; state.events.append(.sabotageEnded)
                }
            } else {
                state.world.puzzles[task.id] = progress
                if progress.completed {
                    state.remainingTicks = min(content.mission.timeLimitSeconds * 30, state.remainingTicks + 180)
                    state.events.append(.taskCompleted(task.id))
                }
            }
        }
        if !dashActive, passagePressed, let (passage, destination) = nearbyPassage(state: state, content: content) {
            let source = state.player
            state.player = destination.center; state.movement = .still; state.dashTicksRemaining = 0
            state.interactionTicks = 0; state.interactionTarget = nil
            state.world.passageCooldownTicks = 90; state.world.passagesUsed += 1
            state.noises.append(contentsOf: [source, state.player].map { NoisePulse(tick: state.tick, position: $0, radius: 3) })
            state.noises = Array(state.noises.suffix(4)); state.events.append(.passageUsed(passage.id))
            return true
        }
        return false
    }
}
