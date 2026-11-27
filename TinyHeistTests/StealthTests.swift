import XCTest
#if SWIFT_PACKAGE
@testable import GameCore
#else
@testable import TinyHeist
#endif

final class StealthTests: XCTestCase {
    func arena(guards: Bool = false, divider: Bool = false) -> GameContent {
        var tiles = (0..<10).map { y in String((0..<12).map { x in x == 0 || x == 11 || y == 0 || y == 9 ? Character("#") : Character(".") }) }
        if divider {
            for y in 1...7 { var row = Array(tiles[y]); row[5] = "#"; tiles[y] = String(row) }
        }
        let map = MuseumMap(id: "test", name: "Stealth Arena", width: 12, height: 10, tiles: tiles,
                            spawn: Cell(x: 2, y: 3), exit: Cell(x: 10, y: 8),
                            relics: [RelicDefinition(id: "r", x: 2, y: 3, value: 100)],
                            sentinels: guards ? [SentinelDefinition(id: "g", patrol: [Cell(x: 3, y: 3)])] : [], rooms: nil, fixtures: nil)
        let mission = MissionDefinition(id: "test", mapId: "test", timeLimitSeconds: 150, lootQuota: 100, bonusQuota: 100, maxCaptureStrikes: 2, seed: 42)
        return GameContent(map: map, mission: mission, configuration: GameConfiguration())
    }

    func testSneakIsHalfWalkSpeedAndDoesNotEmitGuardNoise() {
        var walk = GameSimulation(content: arena())
        var sneak = walk
        let start = walk.state.player
        for _ in 0..<30 {
            walk.tick(input: PlayerInput(direction: Vector2(1, 0)))
            sneak.tick(input: PlayerInput(direction: Vector2(1, 0), sneak: true))
        }
        XCTAssertEqual(walk.state.player.distance(to: start), 3, accuracy: 0.001)
        XCTAssertEqual(sneak.state.player.distance(to: start), 1.5, accuracy: 0.001)
        XCTAssertEqual(sneak.state.movement, .sneaking)
        XCTAssertTrue(sneak.state.noises.isEmpty)
        XCTAssertFalse(walk.state.noises.isEmpty)
    }

    func testDashDurationDistanceCooldownAndHeldInputAbuse() {
        var simulation = GameSimulation(content: arena())
        let start = simulation.state.player
        var starts = 0
        for _ in 0..<12 {
            simulation.tick(input: PlayerInput(direction: Vector2(1, 0), dash: true))
            starts += simulation.state.events.filter { $0 == .dashStarted }.count
        }
        XCTAssertEqual(simulation.state.player.distance(to: start), 2, accuracy: 0.001)
        XCTAssertEqual(simulation.state.dashTicksRemaining, 0)
        XCTAssertGreaterThan(simulation.state.dashCooldownTicks, 0)
        XCTAssertEqual(simulation.state.noises.first?.radius, 6)
        for _ in 0..<300 {
            simulation.tick(input: PlayerInput(dash: true))
            starts += simulation.state.events.filter { $0 == .dashStarted }.count
        }
        XCTAssertEqual(starts, 1, "Holding the button cannot automatically retrigger when cooldown expires.")
        simulation.tick(input: PlayerInput())
        simulation.tick(input: PlayerInput(direction: Vector2(0, 1), dash: true))
        XCTAssertTrue(simulation.state.events.contains(.dashStarted))
        XCTAssertEqual(simulation.state.dashCooldownTicks, 150)
    }

    func testRepeatedDashPressesCannotBypassCooldown() {
        var simulation = GameSimulation(content: arena())
        var starts = 0
        for tick in 0..<100 {
            simulation.tick(input: PlayerInput(direction: Vector2(1, 0), dash: tick % 2 == 0))
            starts += simulation.state.events.filter { $0 == .dashStarted }.count
        }
        XCTAssertEqual(starts, 1)
        XCTAssertEqual(simulation.state.dashCooldownTicks, 51)
    }

    func testDashCannotTunnelThroughWallsOrCollectDuringTheBurst() {
        var content = arena()
        var row = Array(content.map.tiles[3]); row[4] = "#"; content.map.tiles[3] = String(row)
        var simulation = GameSimulation(content: content)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(direction: Vector2(1, 0), interact: true, dash: true)) }
        XCTAssertLessThan(simulation.state.player.x, 4)
        XCTAssertTrue(Collision.canOccupy(simulation.state.player, radius: 0.22, map: content.map))
        XCTAssertEqual(simulation.state.score, 0)
        XCTAssertEqual(simulation.state.interactionTicks, 0)
    }

    func testStationaryPlayerCreatesNoFootstepOrNoiseSpamAndRestartClearsActions() {
        var simulation = GameSimulation(content: arena())
        for _ in 0..<60 {
            simulation.tick(input: PlayerInput())
            XCTAssertTrue(simulation.state.events.isEmpty)
        }
        simulation.tick(input: PlayerInput(dash: true))
        XCTAssertGreaterThan(simulation.state.dashCooldownTicks, 0)
        simulation.restart()
        XCTAssertEqual(simulation.state.dashCooldownTicks, 0)
        XCTAssertEqual(simulation.state.dashTicksRemaining, 0)
        XCTAssertTrue(simulation.state.noises.isEmpty)
        simulation.tick(input: PlayerInput(dash: true))
        XCTAssertTrue(simulation.state.events.contains(.dashStarted))
    }

    func testHearingUsesWalkableDistanceRatherThanHearingThroughASealedWall() {
        let content = arena(divider: true)
        let pulse = NoisePulse(tick: 1, position: Vector2(6.5, 3.5), radius: 6)
        XCTAssertFalse(SentinelController.canHear(pulse, from: Vector2(4.5, 3.5), map: content.map))
        XCTAssertTrue(SentinelController.canHear(NoisePulse(tick: 1, position: Vector2(4.5, 4.5), radius: 2.5), from: Vector2(3.5, 3.5), map: content.map))
    }

    func testGuardChasesSeesTargetThenSearchesFrozenLastKnownPointAndReturns() {
        let content = arena(guards: true, divider: true)
        let definition = content.map.sentinels[0]
        var guardState = SentinelState(id: "g", position: Cell(x: 3, y: 3).center)
        var controller = SentinelController()
        let seen = Vector2(4.5, 3.5)
        for tick in 1...6 {
            _ = controller.update(state: &guardState, definition: definition, map: content.map, player: seen, protected: false, noises: [], tick: tick, tuning: content.configuration)
        }
        XCTAssertEqual(guardState.mode, .chase)
        XCTAssertEqual(guardState.lastKnownPosition, seen)
        let frozen = guardState.lastKnownPosition
        var modes: Set<String> = []
        for tick in 7...210 {
            let hidden = tick < 40 ? Vector2(6.5, 3.5) : Vector2(9.5, 6.5)
            _ = controller.update(state: &guardState, definition: definition, map: content.map, player: hidden, protected: false, noises: [], tick: tick, tuning: content.configuration)
            modes.insert(guardState.mode.rawValue)
            if guardState.mode == .investigate || guardState.mode == .search { XCTAssertEqual(guardState.lastKnownPosition, frozen) }
            XCTAssertTrue(Collision.canOccupy(guardState.position, radius: 0.22, map: content.map))
            XCTAssertEqual(guardState.exposure, 0)
        }
        XCTAssertTrue(modes.contains("investigate"))
        XCTAssertTrue(modes.contains("search"))
        XCTAssertTrue(modes.contains("returning"))
        XCTAssertEqual(guardState.mode, .patrol)
        XCTAssertNil(guardState.lastKnownPosition)
    }

    func testNoiseInvestigatesWithoutVisualCaptureAndSamePulseCannotResetSearchForever() {
        let content = arena(guards: true, divider: true)
        let definition = content.map.sentinels[0]
        var guardState = SentinelState(id: "g", position: Cell(x: 3, y: 3).center)
        var controller = SentinelController()
        let noise = NoisePulse(tick: 1, position: Vector2(4.5, 3.5), radius: 2.5)
        _ = controller.update(state: &guardState, definition: definition, map: content.map, player: Vector2(8.5, 3.5), protected: false, noises: [noise], tick: 1, tuning: content.configuration)
        XCTAssertEqual(guardState.mode, .investigate)
        XCTAssertEqual(guardState.lastKnownPosition, noise.position)
        XCTAssertEqual(guardState.exposure, 0)
        for tick in 2...220 {
            _ = controller.update(state: &guardState, definition: definition, map: content.map, player: Vector2(8.5, 3.5), protected: false, noises: [noise], tick: tick, tuning: content.configuration)
        }
        XCTAssertEqual(guardState.mode, .patrol)
        XCTAssertNil(guardState.lastKnownPosition)
    }

    func testProtectionPreventsReacquiringPlayerFromVisionAndNoise() {
        let content = arena(guards: true)
        var guardState = SentinelState(id: "g", position: Cell(x: 3, y: 3).center)
        var controller = SentinelController()
        for tick in 1...30 {
            _ = controller.update(state: &guardState, definition: content.map.sentinels[0], map: content.map, player: Vector2(4.5, 3.5), protected: true, noises: [NoisePulse(tick: tick, position: Vector2(4.5, 3.5), radius: 6)], tick: tick, tuning: content.configuration)
        }
        XCTAssertEqual(guardState.mode, .patrol)
        XCTAssertEqual(guardState.exposure, 0)
        XCTAssertNil(guardState.lastKnownPosition)
    }

    func testDetectionStartsAChaseButCaptureRequiresReachingThePlayer() {
        var content = arena(guards: true)
        content.map.spawn = Cell(x: 4, y: 3)
        content.configuration.guardSpeed = 0
        content.configuration.guardChaseSpeed = 0
        var simulation = GameSimulation(content: content)
        for _ in 0..<30 { simulation.tick(input: PlayerInput()) }
        XCTAssertTrue(simulation.state.isChased)
        XCTAssertEqual(simulation.state.strikes, 0, "Spotting from across a room cannot capture remotely.")
        for _ in 0..<10 { simulation.tick(input: PlayerInput(direction: Vector2(-1, 0))) }
        XCTAssertEqual(simulation.state.strikes, 1)
        XCTAssertEqual(simulation.state.invulnerableTicks, 54)
        XCTAssertTrue(simulation.state.noises.isEmpty)
        XCTAssertTrue(simulation.state.sentinels.allSatisfy { $0.lastKnownPosition == nil })
    }
}
