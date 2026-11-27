import Foundation

public struct PlayerInput: Codable, Equatable, Sendable {
    public var direction: Vector2
    public var interact: Bool
    public var sneak: Bool
    public var dash: Bool
    public var ability: Bool
    public var takedown: Bool
    public var passage: Bool
    public var puzzle: PuzzleCommand?
    public init(direction: Vector2 = .zero, interact: Bool = false, sneak: Bool = false, dash: Bool = false, ability: Bool = false, takedown: Bool = false, passage: Bool = false, puzzle: PuzzleCommand? = nil) {
        self.direction = direction; self.interact = interact; self.sneak = sneak; self.dash = dash; self.ability = ability
        self.takedown = takedown
        self.passage = passage; self.puzzle = puzzle
    }
}

public enum MissionOutcome: String, Codable, Sendable { case playing, escaped, captured, timedOut }
public enum SentinelMode: String, Codable, Sendable { case patrol, suspicious, investigate, chase, search, returning, disabled }
public enum MovementMode: String, Codable, Sendable { case still, walking, sneaking, dashing }

public struct NoisePulse: Codable, Sendable {
    public var tick: Int
    public var position: Vector2
    public var radius: Double
    public var isDecoy: Bool = false
    public var ownerID: String? = nil
}

public struct SentinelState: Codable, Sendable {
    public var id: String
    public var position: Vector2
    public var facing: Vector2 = Vector2(1, 0)
    public var waypoint: Int = 1
    public var exposure: Double = 0
    public var mode: SentinelMode = .patrol
    public var lastKnownPosition: Vector2?
    public var searchTicks: Int = 0
    public var disabledTicks: Int = 0
    public var downedAtTick: Int = 0
}

public enum GameEvent: Codable, Equatable, Sendable {
    case relicCollected(String), capture, escaped, timedOut
    case dashStarted, playerStep(MovementMode), guardStep(Vector2)
    case guardAlert(String), guardInvestigating(String)
    case guardDown(String), guardRecovered(String), decoyDeployed, decoyDispelled
    case taskCompleted(String), passageUsed(String), sabotageStarted(SabotageKind), sabotageEnded
}

public struct GameState: Codable, Sendable {
    public var tick: Int = 0
    public var player: Vector2
    public var playerFacing: Vector2 = Vector2(0, 1)
    public var sentinels: [SentinelState]
    public var collected: Set<String> = []
    public var carried: [String] = []
    public var score: Int = 0
    public var strikes: Int = 0
    public var remainingTicks: Int
    public var invulnerableTicks: Int = 0
    public var interactionTicks: Int = 0
    public var interactionTarget: String?
    public var outcome: MissionOutcome = .playing
    public var stars: Int = 0
    public var events: [GameEvent] = []
    public var movement: MovementMode = .still
    public var dashTicksRemaining: Int = 0
    public var dashCooldownTicks: Int = 0
    public var noises: [NoisePulse] = []
    public var dashCharges: Int = 1
    public var takedownCooldownTicks: Int = 0
    public var takedownCount: Int = 0
    public var abilityCooldownTicks: Int = 0
    public var decoy: DecoyState?
    public var world = MissionWorldState()
    public var remainingSeconds: Int { max(0, (remainingTicks + 29) / 30) }
    public var exposure: Double { sentinels.map(\.exposure).max() ?? 0 }
    public var isChased: Bool { sentinels.contains { $0.mode == .chase } }
    public var isSearched: Bool { sentinels.contains { $0.mode == .investigate || $0.mode == .search || $0.mode == .suspicious } }
    public var dashCooldownSeconds: Int { (dashCooldownTicks + 29) / 30 }
}

/// The authoritative rules engine. No SpriteKit, UIKit, wall clock or client outcomes.
public struct GameSimulation: Sendable {
    public static let step = 1.0 / 30.0
    public let content: GameContent
    public let operative: Operative
    public private(set) var state: GameState
    private var guardControllers: [String: SentinelController] = [:]
    private var dashWasHeld = false
    private var dashActiveThisTick = false
    private var dashDirection = Vector2.zero
    private var stepDistance: Double = 0
    private var noiseDistance: Double = 0
    private var abilityWasHeld = false
    private var takedownWasHeld = false
    private var passageWasHeld = false
    private var motionHistory: [Vector2] = []
    private var cooperativeID: String?
    private var cooperativeSpawn: Vector2?
    private var cooperativeTeamScore: Int?
    private var cooperativeHeld = false

    public init(content: GameContent, operative: Operative = .shade) {
        self.content = content
        self.operative = operative
        state = GameState(
            player: content.map.spawn.center,
            sentinels: content.map.sentinels.compactMap { definition in
                guard let first = definition.patrol.first else { return nil }
                return SentinelState(id: definition.id, position: first.center, waypoint: definition.patrol.count > 1 ? 1 : 0)
            },
            remainingTicks: content.mission.timeLimitSeconds * 30
        )
        state.dashCharges = operative.maxDashCharges
    }

    public mutating func restart() { self = GameSimulation(content: content, operative: operative) }

    public mutating func tick(input: PlayerInput) {
        state.events.removeAll(keepingCapacity: true)
        guard state.outcome == .playing else { return }
        state.tick += 1
        state.remainingTicks = max(0, state.remainingTicks - 1)
        advanceActorTimers()
        let currentTick = state.tick
        state.noises.removeAll { currentTick - $0.tick > 24 }
        // Expiration wins over extraction on the final tick.
        if state.remainingTicks == 0 { state.outcome = .timedOut; state.events.append(.timedOut); return }
        updateMovement(input: input)
        let traveled = MissionSystems.update(state: &state, content: content, input: input, passagePressed: input.passage && !passageWasHeld, dashActive: dashActiveThisTick)
        passageWasHeld = input.passage
        if traveled { motionHistory.removeAll(); stepDistance = 0; noiseDistance = 0 }
        updateDecoy(requested: input.ability)
        let tookDown = updateTakedown(requested: input.takedown && !takedownWasHeld && !traveled)
        takedownWasHeld = input.takedown
        updateGuards()
        guard state.outcome == .playing else { return }
        updateInteraction(held: input.interact && !dashActiveThisTick && !tookDown && !traveled && input.puzzle == nil)
    }

    private mutating func advanceActorTimers() {
        state.invulnerableTicks = max(0, state.invulnerableTicks - 1)
        state.dashCooldownTicks = max(0, state.dashCooldownTicks - 1)
        if state.dashCooldownTicks == 0 && state.dashCharges < operative.maxDashCharges {
            state.dashCharges += 1
            if state.dashCharges < operative.maxDashCharges { state.dashCooldownTicks = content.configuration.dashCooldownTicks }
        }
        state.takedownCooldownTicks = max(0, state.takedownCooldownTicks - 1)
        state.abilityCooldownTicks = max(0, state.abilityCooldownTicks - 1)
    }

    // Used only by the trusted room authority, never to accept client positions/outcomes.
    mutating func configureCooperativeActor(id: String, spawn: Vector2) {
        cooperativeID = id; cooperativeSpawn = spawn; state.player = spawn
    }
    mutating func prepareCooperativeTick(input: PlayerInput, shared: GameState) {
        importCooperativeWorld(shared)
        state.events.removeAll(keepingCapacity: true)
        guard state.outcome == .playing else { return }
        advanceActorTimers()
        updateMovement(input: input)
        let traveled = MissionSystems.update(state: &state, content: content, input: input, passagePressed: input.passage && !passageWasHeld, dashActive: dashActiveThisTick, advanceTimers: false)
        passageWasHeld = input.passage
        if traveled { motionHistory.removeAll(); stepDistance = 0; noiseDistance = 0 }
        for index in state.noises.indices where state.noises[index].ownerID == nil && state.noises[index].tick == state.tick { state.noises[index].ownerID = cooperativeID }
        updateDecoy(requested: input.ability)
        let hit = updateTakedown(requested: input.takedown && !takedownWasHeld && !traveled)
        takedownWasHeld = input.takedown
        cooperativeHeld = input.interact && !dashActiveThisTick && !hit && !traveled && input.puzzle == nil
    }
    mutating func finishCooperativeTick(shared: GameState) {
        importCooperativeWorld(shared); state.events.removeAll(keepingCapacity: true)
        guard state.outcome == .playing else { return }
        updateInteraction(held: cooperativeHeld)
    }
    private mutating func importCooperativeWorld(_ shared: GameState) {
        let cooldown = state.world.passageCooldownTicks, uses = state.world.passagesUsed
        state.tick = shared.tick; state.remainingTicks = shared.remainingTicks
        state.collected = shared.collected; state.sentinels = shared.sentinels; state.noises = shared.noises
        state.world = shared.world; state.world.passageCooldownTicks = cooldown; state.world.passagesUsed = uses
        cooperativeTeamScore = shared.score
    }
    mutating func cooperativeCapture() {
        state.events.removeAll(keepingCapacity: true); cooperativeHeld = false; applyCapture()
    }
    mutating func cooperativeDispelDecoy() { state.decoy = nil }

    private mutating func updateMovement(input: PlayerInput) {
        let tuning = content.configuration
        let direction = input.direction.bounded
        if direction.length > 0.01 { state.playerFacing = direction.normalized }
        if input.dash && !dashWasHeld && state.dashCharges > 0 && state.dashTicksRemaining == 0 {
            state.dashTicksRemaining = tuning.dashDurationTicks
            state.dashCharges -= 1
            if state.dashCooldownTicks == 0 { state.dashCooldownTicks = tuning.dashCooldownTicks }
            dashDirection = direction.length > 0.01 ? direction.normalized : state.playerFacing
            state.events.append(.dashStarted)
            emitNoise(radius: tuning.dashNoiseRadius)
        }
        dashWasHeld = input.dash
        let dashing = state.dashTicksRemaining > 0
        dashActiveThisTick = dashing
        let mode: MovementMode = dashing ? .dashing : input.sneak ? .sneaking : .walking
        let speed = dashing ? tuning.dashSpeed : input.sneak ? tuning.sneakSpeed : tuning.walkSpeed
        let before = state.player
        state.player = Collision.move(from: before, by: (dashing ? dashDirection : direction) * (speed * Self.step), radius: tuning.playerRadius, map: content.map)
        let distance = before.distance(to: state.player)
        state.movement = distance > 0.001 ? mode : .still
        if dashing { state.dashTicksRemaining -= 1 }
        if distance > 0.001 {
            stepDistance += distance
            if stepDistance >= (input.sneak && !dashing ? 0.55 : 0.7) {
                state.events.append(.playerStep(mode)); stepDistance = 0
            }
            if mode != .sneaking {
                noiseDistance += distance
                if noiseDistance >= 0.9 { emitNoise(radius: dashing ? tuning.dashNoiseRadius : tuning.walkNoiseRadius); noiseDistance = 0 }
            } else { noiseDistance = 0 }
        }
    }

    private mutating func emitNoise(radius: Double, at position: Vector2? = nil, decoy: Bool = false) {
        state.noises.append(NoisePulse(tick: state.tick, position: position ?? state.player, radius: radius, isDecoy: decoy, ownerID: cooperativeID))
        if state.noises.count > 4 { state.noises.removeFirst() }
    }

    private mutating func updateDecoy(requested: Bool) {
        motionHistory.append(state.player)
        if motionHistory.count > 60 { motionHistory.removeFirst() }
        if var decoy = state.decoy {
            decoy.ageTicks += 1; decoy.remainingTicks -= 1
            let next = decoy.trace[min(decoy.ageTicks, decoy.trace.count - 1)]
            let direction = next - decoy.position
            if direction.length > 0.01 { decoy.facing = direction.normalized }
            decoy.position = next
            state.decoy = decoy.remainingTicks > 0 ? decoy : nil
            if state.decoy == nil { state.noises.removeAll { $0.isDecoy && $0.ownerID == cooperativeID } }
            else if decoy.ageTicks % 15 == 0 { emitNoise(radius: 5, at: decoy.position, decoy: true) }
        }
        if requested && !abilityWasHeld && operative == .echo && state.abilityCooldownTicks == 0 && state.decoy == nil {
            let trace = motionHistory.isEmpty ? [state.player] : motionHistory
            let position = trace.first ?? state.player
            state.decoy = DecoyState(position: position, facing: state.playerFacing, trace: trace)
            state.abilityCooldownTicks = 540
            state.events.append(.decoyDeployed)
            emitNoise(radius: 5, at: position, decoy: true)
        }
        abilityWasHeld = requested
    }

    public var lootCapacity: Int? { operative.lootCapacity(for: content.mission) }
    public func canCarry(_ relic: RelicDefinition) -> Bool { lootCapacity.map { state.score + relic.value <= $0 } ?? true }

    public var nearbyTakedownTarget: SentinelState? {
        guard state.takedownCooldownTicks == 0, state.invulnerableTicks == 0, !dashActiveThisTick else { return nil }
        return state.sentinels.first { sentinel in
            guard sentinel.disabledTicks == 0, sentinel.mode != .chase, sentinel.exposure == 0,
                  sentinel.position.distance(to: state.player) <= 0.85 else { return false }
            let offset = (state.player - sentinel.position).normalized
            let facing = sentinel.facing.normalized
            return offset.x * facing.x + offset.y * facing.y <= -0.5 && Visibility.hasLineOfSight(from: state.player, to: sentinel.position, map: content.map)
        }
    }

    public var nearbyRelic: RelicDefinition? {
        content.map.relics.first {
            !state.collected.contains($0.id) && state.player.distance(to: $0.cell.center) <= content.configuration.interactionRange
                && Visibility.hasLineOfSight(from: state.player, to: $0.cell.center, map: content.map)
        }
    }
    public var isAtExit: Bool { state.player.distance(to: content.map.exit.center) <= 0.65 }
    public var canExtract: Bool {
        var quotaState = state; quotaState.score = cooperativeTeamScore ?? state.score
        return MissionSystems.canExtract(state: quotaState, content: content)
    }
    public var perceptionTuning: GameConfiguration {
        var tuning = content.configuration
        if MissionSystems.activeKind(state: state, content: content) == .blackout { tuning.visionRange *= 0.6 }
        return tuning
    }
    public var interactionProgress: Double { min(1, Double(state.interactionTicks) / Double(interactionTickCount)) }
    private var interactionTickCount: Int { max(1, Int(ceil(content.configuration.interactionDuration * 30))) }

    // Resolve a fresh press before patrol movement so the guard cannot step out
    // of an eligible tap during this tick. Loot/extraction keep their held input.
    private mutating func updateTakedown(requested: Bool) -> Bool {
        guard requested, let sentinel = nearbyTakedownTarget,
              let index = state.sentinels.firstIndex(where: { $0.id == sentinel.id }) else { return false }
        state.sentinels[index].disabledTicks = 450
        state.sentinels[index].downedAtTick = state.tick
        state.sentinels[index].mode = .disabled
        state.sentinels[index].exposure = 0
        state.sentinels[index].lastKnownPosition = nil
        state.sentinels[index].searchTicks = 0
        guardControllers[sentinel.id] = nil
        state.takedownCooldownTicks = operative.takedownCooldownTicks
        state.takedownCount += 1
        state.events.append(.guardDown(sentinel.id))
        if !operative.silentTakedown { emitNoise(radius: 5, at: sentinel.position) }
        return true
    }

    private mutating func updateInteraction(held: Bool) {
        let relic = nearbyRelic
        let target = relic.flatMap { canCarry($0) ? $0.id : nil } ?? (isAtExit && canExtract ? "__exit" : nil)
        guard held, let target else { state.interactionTarget = nil; state.interactionTicks = 0; return }
        if state.interactionTarget != target { state.interactionTarget = target; state.interactionTicks = 0 }
        state.interactionTicks += 1
        guard state.interactionTicks >= interactionTickCount else { return }
        state.interactionTicks = 0
        state.interactionTarget = nil
        if let relic, target == relic.id {
            state.collected.insert(relic.id)
            state.carried.append(relic.id)
            state.score += relic.value
            state.events.append(.relicCollected(relic.id))
        } else {
            state.outcome = .escaped
            state.stars = 1 + (state.score >= content.mission.bonusQuota ? 1 : 0) + (state.strikes == 0 ? 1 : 0)
            state.events.append(.escaped)
        }
    }

    private mutating func updateGuards() {
        var capture = false
        let clues = state.sentinels.filter { $0.disabledTicks > 0 }.map { GuardClue(id: $0.id, position: $0.position, downedAtTick: $0.downedAtTick) }
        for index in state.sentinels.indices {
            var guardState = state.sentinels[index]
            // The takedown tick starts the full 15-second rest; recovery counts
            // down from the following tick, with no patrol step on the hit.
            if guardState.disabledTicks > 0 && guardState.downedAtTick == state.tick { continue }
            guard let definition = content.map.sentinels.first(where: { $0.id == guardState.id }), !definition.patrol.isEmpty else { continue }
            var controller = guardControllers[guardState.id] ?? SentinelController()
            let previousMode = guardState.mode
            let wasDisabled = guardState.disabledTicks > 0
            let events = controller.update(state: &guardState, definition: definition, map: content.map, player: state.player, protected: state.invulnerableTicks > 0, noises: state.noises, tick: state.tick, tuning: perceptionTuning, downedGuards: clues, decoy: state.decoy?.position)
            state.events.append(contentsOf: events)
            if wasDisabled && guardState.disabledTicks == 0 { state.events.append(.guardRecovered(guardState.id)) }
            if guardState.mode == .chase && previousMode != .chase { state.events.append(.guardAlert(guardState.id)) }
            if guardState.mode == .investigate && previousMode != .investigate && previousMode != .chase { state.events.append(.guardInvestigating(guardState.id)) }
            guardControllers[guardState.id] = controller
            if let decoy = state.decoy, guardState.disabledTicks == 0, guardState.mode != .chase,
               guardState.position.distance(to: decoy.position) <= 0.65,
               Visibility.canSee(from: guardState.position, facing: guardState.facing, target: decoy.position, range: perceptionTuning.visionRange, degrees: content.configuration.visionDegrees, map: content.map) {
                state.decoy = nil; state.noises.removeAll { $0.isDecoy && $0.ownerID == cooperativeID }; state.events.append(.decoyDispelled)
            }
            if guardState.exposure + 0.000001 >= content.configuration.captureExposure && guardState.position.distance(to: state.player) <= content.configuration.captureRange { capture = true }
            state.sentinels[index] = guardState
        }
        if capture { applyCapture() }
    }

    private mutating func applyCapture() {
        state.strikes += 1
        // Drop the most recently carried token back on its original pedestal.
        if let dropped = state.carried.popLast(), let definition = content.map.relics.first(where: { $0.id == dropped }) {
            state.collected.remove(dropped)
            state.score -= definition.value
        }
        state.events.append(.capture)
        state.interactionTicks = 0
        state.interactionTarget = nil
        state.dashTicksRemaining = 0
        state.movement = .still
        if let cooperativeID { state.noises.removeAll { $0.ownerID == cooperativeID } }
        else { state.noises.removeAll() }
        state.decoy = nil
        motionHistory.removeAll()
        stepDistance = 0; noiseDistance = 0
        guardControllers.removeAll()
        if cooperativeID == nil {
        for index in state.sentinels.indices {
            state.sentinels[index].exposure = 0
            state.sentinels[index].lastKnownPosition = nil
            state.sentinels[index].searchTicks = 0
            state.sentinels[index].mode = state.sentinels[index].disabledTicks > 0 ? .disabled : .returning
        }
        }
        if state.strikes >= content.mission.maxCaptureStrikes {
            state.outcome = .captured
        } else {
            state.player = cooperativeSpawn ?? content.map.spawn.center
            state.invulnerableTicks = 60
        }
    }
}

/// Frame-time adapter with bounded catch-up. Pauses/resume reset this clock to prevent time jumps.
public struct FixedStepClock {
    public private(set) var accumulator: Double = 0
    public init() {}
    public mutating func reset() { accumulator = 0 }
    public mutating func advance(elapsed: Double, step: () -> Void) {
        guard elapsed.isFinite, elapsed > 0 else { return }
        accumulator += min(elapsed, 0.25)
        while accumulator + 0.0000001 >= GameSimulation.step {
            step()
            accumulator -= GameSimulation.step
        }
    }
}
