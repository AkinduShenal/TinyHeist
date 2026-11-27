import Foundation

/// Per-guard perception and short-lived memory. A lost target is never refreshed from hidden player state.
struct SentinelController: Sendable {
    private var route: [Cell] = []
    private var routeGoal: Cell?
    private var lastNoiseTick = -1
    private var stepDistance: Double = 0
    private var discoveredGuards: [String: Int] = [:]

    mutating func update(state: inout SentinelState, definition: SentinelDefinition, map: MuseumMap,
                         player: Vector2, protected: Bool, noises: [NoisePulse], tick: Int,
                         tuning: GameConfiguration, downedGuards: [GuardClue] = [], decoy: Vector2? = nil) -> [GameEvent] {
        if state.disabledTicks > 0 {
            state.disabledTicks -= 1; state.exposure = 0; state.lastKnownPosition = nil
            state.mode = state.disabledTicks == 0 ? .search : .disabled
            if state.disabledTicks == 0 { state.searchTicks = tuning.guardSearchTicks; routeGoal = nil }
            return []
        }
        let sees = !protected && Visibility.canSee(from: state.position, facing: state.facing, target: player,
                                                   range: tuning.visionRange, degrees: tuning.visionDegrees, map: map)
        if sees {
            state.exposure += GameSimulation.step
            state.lastKnownPosition = player
            state.searchTicks = tuning.guardSearchTicks
            state.mode = state.exposure + 0.000001 >= 0.2 || state.mode == .chase ? .chase : .suspicious
        } else {
            state.exposure = 0
            if state.mode == .chase || state.mode == .suspicious { state.mode = .investigate; routeGoal = nil }
            if !protected, let noise = noises.reversed().first(where: { $0.tick > lastNoiseTick && Self.canHear($0, from: state.position, map: map) }) {
                lastNoiseTick = noise.tick
                state.lastKnownPosition = noise.position
                state.searchTicks = tuning.guardSearchTicks
                state.mode = .investigate
                routeGoal = nil
            }
            if !protected, let clue = downedGuards.first(where: {
                $0.id != state.id && discoveredGuards[$0.id] != $0.downedAtTick && Visibility.canSee(from: state.position, facing: state.facing, target: $0.position, range: tuning.visionRange, degrees: tuning.visionDegrees, map: map)
            }) {
                discoveredGuards[clue.id] = clue.downedAtTick
                state.lastKnownPosition = clue.position; state.searchTicks = tuning.guardSearchTicks
                state.mode = .investigate; routeGoal = nil
            }
            if !protected, let decoy, Visibility.canSee(from: state.position, facing: state.facing, target: decoy, range: tuning.visionRange, degrees: tuning.visionDegrees, map: map) {
                if state.lastKnownPosition?.cell != decoy.cell { routeGoal = nil }
                state.lastKnownPosition = decoy; state.searchTicks = tuning.guardSearchTicks; state.mode = .investigate
            }
        }

        let before = state.position
        switch state.mode {
        case .disabled: return []
        case .suspicious:
            if let target = state.lastKnownPosition { state.facing = (target - state.position).normalized }
        case .chase:
            if let target = state.lastKnownPosition {
                // Visible targets can be approached directly; walls/radius still own movement.
                approach(target, state: &state, speed: tuning.guardChaseSpeed, map: map)
            }
        case .investigate:
            if let target = state.lastKnownPosition {
                follow(to: target.cell, state: &state, speed: tuning.guardSpeed, map: map)
                if state.position.distance(to: target.cell.center) < 0.05 {
                    state.mode = .search; state.searchTicks = tuning.guardSearchTicks; routeGoal = nil
                }
            } else { state.mode = .returning }
        case .search:
            state.searchTicks = max(0, state.searchTicks - 1)
            let angle = atan2(state.facing.y, state.facing.x) + .pi / 45
            state.facing = Vector2(cos(angle), sin(angle))
            if state.searchTicks == 0 {
                state.mode = .returning; state.lastKnownPosition = nil
                state.waypoint = definition.patrol.indices.min { state.position.distance(to: definition.patrol[$0].center) < state.position.distance(to: definition.patrol[$1].center) } ?? 0
                routeGoal = nil
            }
        case .returning, .patrol:
            let goal = definition.patrol[state.waypoint % definition.patrol.count]
            follow(to: goal, state: &state, speed: tuning.guardSpeed, map: map)
            if state.position.distance(to: goal.center) < 0.03 {
                state.position = goal.center; state.mode = .patrol
                state.waypoint = (state.waypoint + 1) % definition.patrol.count
                routeGoal = nil
            }
        }
        stepDistance += before.distance(to: state.position)
        if stepDistance >= 0.8 { stepDistance = 0; return [.guardStep(state.position)] }
        return []
    }

    static func canHear(_ noise: NoisePulse, from position: Vector2, map: MuseumMap) -> Bool {
        guard position.distance(to: noise.position) <= noise.radius else { return false }
        if position.cell == noise.position.cell { return true }
        let path = Navigation.path(from: position.cell, to: noise.position.cell, in: map)
        return !path.isEmpty && Double(path.count) <= noise.radius
    }

    private mutating func follow(to goal: Cell, state: inout SentinelState, speed: Double, map: MuseumMap) {
        if routeGoal != goal {
            routeGoal = goal
            route = Navigation.path(from: state.position.cell, to: goal, in: map)
            if state.position.distance(to: state.position.cell.center) > 0.03 { route.insert(state.position.cell, at: 0) }
        }
        while let first = route.first, state.position.distance(to: first.center) < 0.03 { route.removeFirst() }
        if let next = route.first { approach(next.center, state: &state, speed: speed, map: map) }
        else if state.position.cell == goal { approach(goal.center, state: &state, speed: speed, map: map) }
    }

    private func approach(_ target: Vector2, state: inout SentinelState, speed: Double, map: MuseumMap) {
        let offset = target - state.position
        guard offset.length > 0.001 else { return }
        state.facing = offset.normalized
        state.position = Collision.move(from: state.position, by: state.facing * min(offset.length, speed * GameSimulation.step), radius: 0.22, map: map)
    }
}
