import Foundation

/// Dedicated-server authority. Inputs are commands; every position, reward and result is computed here.
public struct CooperativeGame {
    public let content: GameContent
    public private(set) var world: GameState
    private var actors: [String: GameSimulation] = [:]
    private var members: [OnlineMember]
    private var controllers: [String: SentinelController] = [:]
    private var targets: [String: String] = [:]
    private var eventID = 0
    private var events: [CooperativeEvent] = []

    public init(content: GameContent, members: [OnlineMember]) throws {
        guard (2...4).contains(members.count), Set(members.map(\.id)).count == members.count,
              members.allSatisfy({ !$0.id.isEmpty && !$0.name.isEmpty && $0.name.count <= 16 }) else { throw ContentError.invalid("A co-op room requires 2–4 distinct players.") }
        self.content = content; self.members = members
        world = GameSimulation(content: content).state
        let spawnCells = Navigation.reachable(from: content.map.spawn, in: content.map).sorted {
            let a = abs($0.x - content.map.spawn.x) + abs($0.y - content.map.spawn.y)
            let b = abs($1.x - content.map.spawn.x) + abs($1.y - content.map.spawn.y)
            return a == b ? ($0.y == $1.y ? $0.x < $1.x : $0.y < $1.y) : a < b
        }
        for (index, member) in members.enumerated() {
            var actor = GameSimulation(content: content, operative: member.operative)
            actor.configureCooperativeActor(id: member.id, spawn: spawnCells[index % spawnCells.count].center)
            actors[member.id] = actor
        }
    }

    public mutating func tick(inputs: [String: PlayerInput]) {
        guard world.outcome == .playing else { return }
        world.tick += 1; world.remainingTicks = max(0, world.remainingTicks - 1)
        let tick = world.tick; world.noises.removeAll { tick - $0.tick > 24 }
        if world.remainingTicks == 0 { world.outcome = .timedOut; emit(.timedOut); return }
        world.events.removeAll()
        _ = MissionSystems.update(state: &world, content: content, input: PlayerInput(), passagePressed: false, dashActive: false)
        for event in world.events { emit(event) }; world.events.removeAll()
        for member in members {
            guard var actor = actors[member.id] else { continue }
            actor.prepareCooperativeTick(input: inputs[member.id] ?? PlayerInput(), shared: world)
            actors[member.id] = actor; merge(actor)
            for event in actor.state.events { emit(event, playerID: member.id) }
        }
        updateGuards()
        for member in members {
            guard var actor = actors[member.id] else { continue }
            actor.finishCooperativeTick(shared: world); actors[member.id] = actor; merge(actor)
            for event in actor.state.events { emit(event, playerID: member.id) }
            if actor.state.outcome == .escaped {
                world.outcome = .escaped
                world.stars = 1 + (world.score >= content.mission.bonusQuota ? 1 : 0) + (actors.values.allSatisfy { $0.state.strikes == 0 } ? 1 : 0)
                break
            }
        }
        if !actors.values.contains(where: { $0.state.outcome == .playing }) && world.outcome == .playing { world.outcome = .captured }
    }

    private mutating func merge(_ actor: GameSimulation) {
        // Eliminated actors still import the latest shared world before this merge.
        world.collected = actor.state.collected; world.sentinels = actor.state.sentinels
        world.noises = actor.state.noises; world.world = actor.state.world
        world.world.passageCooldownTicks = 0; world.world.passagesUsed = 0
        world.remainingTicks = actor.state.remainingTicks
        world.score = actors.values.reduce(0) { $0 + $1.state.score }
    }

    public mutating func removePlayer(_ id: String) {
        if let actor = actors.removeValue(forKey: id) {
            for relic in actor.state.carried { world.collected.remove(relic) }
            world.noises.removeAll { $0.ownerID == id }
            world.score = actors.values.reduce(0) { $0 + $1.state.score }
        }
        members.removeAll { $0.id == id }
        if actors.isEmpty { world.outcome = .captured }
    }

    public mutating func snapshot() -> CooperativeSnapshot {
        let players = members.compactMap { member -> CooperativePlayerSnapshot? in
            guard var state = actors[member.id]?.state else { return nil }
            let cooldown = state.world.passageCooldownTicks, uses = state.world.passagesUsed
            state.world = MissionWorldState(); state.world.passageCooldownTicks = cooldown; state.world.passagesUsed = uses
            state.sentinels = []; state.noises = []; state.collected = []; state.carried = []; state.events = []
            if state.decoy != nil { state.decoy?.trace = [] }
            return CooperativePlayerSnapshot(id: member.id, name: member.name, operative: member.operative, state: state)
        }
        var shared = world; shared.player = .zero; shared.events = []
        let result = CooperativeSnapshot(world: shared, players: players, guardTargets: targets, events: events)
        events.removeAll(keepingCapacity: true)
        return result
    }

    private mutating func emit(_ event: GameEvent, playerID: String? = nil) {
        eventID += 1; events.append(CooperativeEvent(id: eventID, playerID: playerID, event: event))
        if events.count > 256 { events.removeFirst(events.count - 256) }
    }

    private mutating func updateGuards() {
        var tuning = content.configuration
        if MissionSystems.activeKind(state: world, content: content) == .blackout { tuning.visionRange *= 0.6 }
        let clues = world.sentinels.filter { $0.disabledTicks > 0 }.map { GuardClue(id: $0.id, position: $0.position, downedAtTick: $0.downedAtTick) }
        for index in world.sentinels.indices {
            var sentinel = world.sentinels[index]
            if sentinel.disabledTicks > 0 && sentinel.downedAtTick == world.tick { controllers[sentinel.id] = nil; targets[sentinel.id] = nil; continue }
            guard let definition = content.map.sentinels.first(where: { $0.id == sentinel.id }) else { continue }
            let eligible = members.filter { member in
                guard let state = actors[member.id]?.state else { return false }
                return state.outcome == .playing && state.invulnerableTicks == 0 && Visibility.canSee(from: sentinel.position, facing: sentinel.facing, target: state.player, range: tuning.visionRange, degrees: tuning.visionDegrees, map: content.map)
            }
            let target = eligible.min { (actors[$0.id]?.state.player.distance(to: sentinel.position) ?? .infinity) < (actors[$1.id]?.state.player.distance(to: sentinel.position) ?? .infinity) }
            if targets[sentinel.id] != target?.id { sentinel.exposure = 0 }
            targets[sentinel.id] = target?.id
            let ghost = members.compactMap { member -> (String, DecoyState)? in
                guard let state = actors[member.id]?.state, state.invulnerableTicks == 0, let decoy = state.decoy else { return nil }
                return (member.id, decoy)
            }.filter { Visibility.canSee(from: sentinel.position, facing: sentinel.facing, target: $0.1.position, range: tuning.visionRange, degrees: tuning.visionDegrees, map: content.map) }.min { $0.1.position.distance(to: sentinel.position) < $1.1.position.distance(to: sentinel.position) }
            var controller = controllers[sentinel.id] ?? SentinelController()
            let before = sentinel.mode, disabled = sentinel.disabledTicks > 0
            let noises = world.noises.filter { noise in noise.ownerID.flatMap { actors[$0]?.state.invulnerableTicks } == 0 }
            let sound = controller.update(state: &sentinel, definition: definition, map: content.map, player: target.flatMap { actors[$0.id]?.state.player } ?? Vector2(-1000, -1000), protected: false, noises: noises, tick: world.tick, tuning: tuning, downedGuards: clues, decoy: ghost?.1.position)
            controllers[sentinel.id] = controller
            for event in sound { emit(event) }
            if disabled && sentinel.disabledTicks == 0 { emit(.guardRecovered(sentinel.id)) }
            if sentinel.mode == .chase && before != .chase { emit(.guardAlert(sentinel.id)) }
            if sentinel.mode == .investigate && before != .investigate { emit(.guardInvestigating(sentinel.id)) }
            if let ghost, sentinel.disabledTicks == 0, sentinel.mode != .chase, sentinel.position.distance(to: ghost.1.position) <= 0.65 {
                actors[ghost.0]?.cooperativeDispelDecoy(); world.noises.removeAll { $0.isDecoy && $0.ownerID == ghost.0 }; emit(.decoyDispelled, playerID: ghost.0)
            }
            world.sentinels[index] = sentinel
            if let target, var actor = actors[target.id], sentinel.exposure + 0.000001 >= tuning.captureExposure, sentinel.position.distance(to: actor.state.player) <= tuning.captureRange {
                actor.cooperativeCapture(); actors[target.id] = actor
                world.collected = actor.state.collected; world.noises.removeAll { $0.ownerID == target.id }
                world.score = actors.values.reduce(0) { $0 + $1.state.score }
                for event in actor.state.events { emit(event, playerID: target.id) }
                world.sentinels[index].exposure = 0; targets[sentinel.id] = nil
            }
        }
    }
}
