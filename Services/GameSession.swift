import SwiftUI
import SpriteKit

@MainActor
final class GameSession: ObservableObject {
    @Published private(set) var state: GameState
    @Published private(set) var isPaused = false
    @Published private(set) var notice: String?
    @Published private(set) var activePuzzleID: String?
    let content: GameContent
    let operative: Operative
    let randomRun: Bool
    private(set) var simulation: GameSimulation
    @Published var input = PlayerInput()
    private var clock = FixedStepClock()
    private var lastFrame: TimeInterval?
    private var noticeExpiry = 0
    var onEvent: ((GameEvent) -> Void)?
    var onFinish: (() -> Void)?
    var onPauseChange: ((Bool) -> Void)?

    init(content: GameContent, operative: Operative = .shade, randomRun: Bool = false) {
        self.content = content
        self.operative = operative
        self.randomRun = randomRun
        simulation = GameSimulation(content: content, operative: operative)
        state = simulation.state
    }

    var interactionProgress: Double { simulation.interactionProgress }
    var activePuzzle: TaskDefinition? { activePuzzleID.flatMap { MissionSystems.puzzle(id: $0, state: state, content: content) } }
    var puzzleProgress: PuzzleProgress {
        activePuzzleID == "__repair" ? state.world.repair : state.world.puzzles[activePuzzleID ?? "", default: PuzzleProgress()]
    }
    var sabotageKind: SabotageKind? { MissionSystems.activeKind(state: state, content: content) }
    var tasksSatisfied: Bool { MissionSystems.tasksSatisfied(state: state, content: content) }
    var context: String {
        if let notice { return notice }
        if simulation.nearbyTakedownTarget != nil { return "Tap TAKEDOWN · instant hit from behind · disables the sentinel for 15 seconds" }
        if state.isChased { return "CHASED · Break line of sight. Dash is loud; walls help you escape." }
        if state.isSearched { return "SEARCHING · Sneak quietly while the sentinel checks the last clue." }
        if let relic = simulation.nearbyRelic, simulation.canCarry(relic) {
            return "Hold COLLECT · +\(relic.value) relic points"
        }
        if let task = MissionSystems.nearbyPuzzle(state: state, content: content) { return "Tap \(task.id == "__repair" ? "REPAIR" : "TASK") · \(task.title) · guards keep moving" }
        if let (passage, _) = MissionSystems.nearbyPassage(state: state, content: content) { return "Tap PASSAGE · \(passage.name) · noisy shortcut to the matching marker" }
        if simulation.isAtExit {
            if !tasksSatisfied { return "EXIT LOCKED · Finish the marked tasks before extracting." }
            if sabotageKind == .exitSeal { return "EXIT SEALED · Repair the circuit or wait for the visible countdown." }
            return state.score >= content.mission.lootQuota ? "Hold EXTRACT to finish the mission" : "Find \(content.mission.lootQuota - state.score) more relic points"
        }
        if simulation.nearbyRelic != nil { return "BAG LIMIT · Choose a smaller relic or extract with your quota." }
        if let kind = sabotageKind { return kind == .blackout ? "BLACKOUT · Vision is reduced. Find the blue repair console, or wait for power." : "EXIT SEALED · Restore the blue console, or wait for the seal to expire." }
        if !tasksSatisfied { return "Complete the cyan tasks and collect \(content.mission.lootQuota) points. Violet markers link secret passages." }
        return state.score >= content.mission.lootQuota ? "Quota secured. Reach the green exit." : "Collect \(content.mission.lootQuota) points. Avoid the sentinel’s light."
    }
    var actionLabel: String {
        if simulation.nearbyTakedownTarget != nil { return "TAKEDOWN" }
        if let relic = simulation.nearbyRelic, simulation.canCarry(relic) { return "COLLECT" }
        if let task = MissionSystems.nearbyPuzzle(state: state, content: content) { return task.id == "__repair" ? "REPAIR" : "TASK" }
        if MissionSystems.nearbyPassage(state: state, content: content) != nil { return "PASSAGE" }
        if simulation.isAtExit && simulation.canExtract { return "EXTRACT" }
        if simulation.nearbyRelic != nil { return "BAG FULL" }
        return simulation.isAtExit ? "EXTRACT" : "INTERACT"
    }
    var canInteract: Bool { simulation.nearbyTakedownTarget != nil || simulation.nearbyRelic.map(simulation.canCarry) == true || MissionSystems.nearbyPuzzle(state: state, content: content) != nil || MissionSystems.nearbyPassage(state: state, content: content) != nil || (simulation.isAtExit && simulation.canExtract) }

    func instantAction() {
        guard !isPaused, state.outcome == .playing else { return }
        if actionLabel == "TAKEDOWN" { input.takedown = true }
        else if actionLabel == "PASSAGE" { input.passage = true }
        else if let task = MissionSystems.nearbyPuzzle(state: state, content: content) { input = PlayerInput(); activePuzzleID = task.id }
    }
    func puzzleChoice(_ choice: Int) {
        guard let task = activePuzzle, !isPaused else { return }
        input.puzzle = PuzzleCommand(id: task.id, choice: choice)
    }
    func closePuzzle() { activePuzzleID = nil; input = PlayerInput() }

    func frame(at time: TimeInterval) {
        defer { lastFrame = time }
        guard !isPaused, state.outcome == .playing else { return }
        guard let previous = lastFrame else { return }
        var emitted: [GameEvent] = []
        clock.advance(elapsed: time - previous) {
            simulation.tick(input: input)
            if input.dash { input.dash = false }
            if input.ability { input.ability = false }
            if input.takedown { input.takedown = false }
            if input.passage { input.passage = false }
            input.puzzle = nil
            emitted.append(contentsOf: simulation.state.events)
        }
        if simulation.state.tick != state.tick {
            state = simulation.state
            if activePuzzleID != nil && activePuzzle == nil { closePuzzle() }
            if state.tick > noticeExpiry { notice = nil }
            for event in emitted {
                if event == .capture { notice = "Captured · last relic dropped · \(content.mission.maxCaptureStrikes - state.strikes) chance left"; noticeExpiry = state.tick + 90 }
                if case .guardDown = event { notice = operative.silentTakedown ? "Silent takedown · 15 seconds to make your move" : "Sentinel down · nearby guards may hear or discover them"; noticeExpiry = state.tick + 60 }
                if event == .decoyDeployed { notice = "Hologram deployed · move while the sentinel checks the decoy"; noticeExpiry = state.tick + 60 }
                if case .taskCompleted = event { notice = "Task complete · +6 seconds (up to the mission time limit)"; noticeExpiry = state.tick + 75 }
                if case .passageUsed = event { notice = "Passage crossed · nearby guards can hear it · 3s recharge"; noticeExpiry = state.tick + 60 }
                if event == .sabotageEnded { notice = "System restored · the mission continues"; noticeExpiry = state.tick + 60 }
                if event == .capture { activePuzzleID = nil }
                onEvent?(event)
            }
            if state.outcome != .playing { input = PlayerInput(); onFinish?() }
        }
    }

    func pause() { isPaused = true; activePuzzleID = nil; input = PlayerInput(); lastFrame = nil; clock.reset(); if state.outcome == .playing { onPauseChange?(true) } }
    func resume() { input = PlayerInput(); clock.reset(); lastFrame = nil; isPaused = false; onPauseChange?(false) }
    func restart() {
        simulation.restart(); state = simulation.state; input = PlayerInput()
        notice = nil; activePuzzleID = nil; lastFrame = nil; clock.reset(); isPaused = false
        onPauseChange?(false)
    }
}
