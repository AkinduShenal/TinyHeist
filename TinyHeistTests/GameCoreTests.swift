import XCTest
#if SWIFT_PACKAGE
@testable import GameCore
#else
@testable import TinyHeist
#endif

final class GameCoreTests: XCTestCase {
    func fixture() throws -> GameContent {
        #if SWIFT_PACKAGE
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let map = try JSONDecoder().decode(MuseumMap.self, from: Data(contentsOf: root.appendingPathComponent("GameData/maps/museum_01.json")))
        let mission = try JSONDecoder().decode(MissionDefinition.self, from: Data(contentsOf: root.appendingPathComponent("GameData/missions/mission_01.json")))
        try MapValidator.validate(map, mission: mission)
        return GameContent(map: map, mission: mission, configuration: GameConfiguration())
        #else
        return try GameContent.load()
        #endif
    }

    func testSuppliedMapAndMissionLoadAndValidate() throws {
        let content = try fixture()
        XCTAssertEqual(content.map.width, 15)
        XCTAssertEqual(content.map.height, 11)
        XCTAssertEqual(content.map.sentinels.count, 1)
        XCTAssertEqual(content.mission.lootQuota, 500)
        XCTAssertTrue(Navigation.reachable(from: content.map.spawn, in: content.map).contains(content.map.exit))
    }

    func testInvalidMapDataRejected() throws {
        let content = try fixture()
        var map = content.map
        map.tiles[1] = "##"
        XCTAssertThrowsError(try MapValidator.validate(map, mission: content.mission))
        map = content.map; map.tiles[1] = "#X....#.......#"
        XCTAssertThrowsError(try MapValidator.validate(map, mission: content.mission))
        map = content.map; map.spawn = Cell(x: 0, y: 0)
        XCTAssertThrowsError(try MapValidator.validate(map, mission: content.mission))
        map = content.map; map.exit = Cell(x: 6, y: 1)
        XCTAssertThrowsError(try MapValidator.validate(map, mission: content.mission))
        map = content.map; map.relics[1].id = map.relics[0].id
        XCTAssertThrowsError(try MapValidator.validate(map, mission: content.mission))
        map = content.map; map.sentinels[0].patrol = []
        XCTAssertThrowsError(try MapValidator.validate(map, mission: content.mission))
    }

    func testUnreachableExitRelicAndImpossibleQuotaRejected() throws {
        var content = try fixture()
        content.map.tiles[8] = "#..#......#..##"
        content.map.tiles[9] = "#...........#.#"
        XCTAssertThrowsError(try MapValidator.validate(content.map, mission: content.mission))
        content = try fixture(); content.mission.lootQuota = 900; content.mission.bonusQuota = 1000
        XCTAssertThrowsError(try MapValidator.validate(content.map, mission: content.mission))
        content = try fixture(); content.map.relics[0].x = 0
        XCTAssertThrowsError(try MapValidator.validate(content.map, mission: content.mission))
    }

    func testMovementNormalizesDiagonalAndAnalogInput() throws {
        var content = try fixture(); content.map.spawn = Cell(x: 4, y: 7); content.map.sentinels = []
        var horizontal = GameSimulation(content: content)
        var diagonal = horizontal
        let start = horizontal.state.player
        for _ in 0..<10 {
            horizontal.tick(input: PlayerInput(direction: Vector2(1, 0)))
            diagonal.tick(input: PlayerInput(direction: Vector2(1, 1)))
        }
        XCTAssertEqual(horizontal.state.player.distance(to: start), diagonal.state.player.distance(to: start), accuracy: 0.001)
        XCTAssertEqual(horizontal.state.player.distance(to: start), 1, accuracy: 0.001)
        var analog = GameSimulation(content: content)
        analog.tick(input: PlayerInput(direction: Vector2(0.5, 0)))
        XCTAssertEqual(analog.state.player.x - start.x, 0.05, accuracy: 0.001)
    }

    func testWallsBoundsSlidingAndNoTunneling() throws {
        let map = try fixture().map
        let blocked = Collision.move(from: Vector2(1.5, 1.5), by: Vector2(-10, -10), radius: 0.22, map: map)
        XCTAssertGreaterThanOrEqual(blocked.x, 1.22 - 0.001)
        XCTAssertGreaterThanOrEqual(blocked.y, 1.22 - 0.001)
        XCTAssertTrue(Collision.canOccupy(blocked, radius: 0.22, map: map))
        let acrossWall = Collision.move(from: Vector2(5.5, 1.5), by: Vector2(5, 0), radius: 0.22, map: map)
        XCTAssertLessThan(acrossWall.x, 6)
        let sliding = Collision.move(from: Vector2(5.75, 1.5), by: Vector2(1, 1), radius: 0.22, map: map)
        XCTAssertGreaterThan(sliding.y, 2)
    }

    func testNonfiniteInputDoesNotCorruptState() throws {
        var simulation = GameSimulation(content: try fixture())
        let start = simulation.state.player
        simulation.tick(input: PlayerInput(direction: Vector2(.nan, .infinity)))
        XCTAssertEqual(simulation.state.player, start)
    }

    func testVisionConeRangeAndWallOcclusion() throws {
        let map = try fixture().map
        XCTAssertTrue(Visibility.canSee(from: Vector2(8.5, 3.5), facing: Vector2(1, 0), target: Vector2(10.5, 3.5), range: 4, degrees: 75, map: map))
        XCTAssertFalse(Visibility.canSee(from: Vector2(8.5, 3.5), facing: Vector2(1, 0), target: Vector2(7.5, 3.5), range: 4, degrees: 75, map: map))
        XCTAssertFalse(Visibility.canSee(from: Vector2(5.5, 1.5), facing: Vector2(1, 0), target: Vector2(7.5, 1.5), range: 4, degrees: 75, map: map))
        XCTAssertFalse(Visibility.canSee(from: Vector2(8.5, 3.5), facing: Vector2(1, 0), target: Vector2(13.5, 3.5), range: 4, degrees: 75, map: map))
    }

    func testGuardPatrolFollowsFloorAndMoves() throws {
        let content = try fixture()
        var simulation = GameSimulation(content: content)
        let start = simulation.state.sentinels[0].position
        var moved = false
        for _ in 0..<600 {
            simulation.tick(input: PlayerInput())
            moved = moved || simulation.state.sentinels[0].position.distance(to: start) > 0.5
            XCTAssertTrue(Collision.canOccupy(simulation.state.sentinels[0].position, radius: 0.22, map: content.map))
        }
        XCTAssertTrue(moved)
        let path = Navigation.path(from: Cell(x: 1, y: 1), to: content.map.exit, in: content.map)
        XCTAssertEqual(path.last, content.map.exit)
        XCTAssertTrue(path.allSatisfy(content.map.isFloor))
    }

    func testHoldInteractionTokenUniquenessAndReleaseReset() throws {
        var content = try fixture(); content.map.spawn = content.map.relics[0].cell; content.map.sentinels = []
        var simulation = GameSimulation(content: content)
        for _ in 0..<6 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.score, 0)
        simulation.tick(input: PlayerInput())
        XCTAssertEqual(simulation.state.interactionTicks, 0)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.score, 100)
        for _ in 0..<60 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.score, 100)
        XCTAssertEqual(simulation.state.collected, ["r1"])
    }

    func testExitRequiresQuotaAndHeldInteraction() throws {
        var content = try fixture(); content.map.sentinels = []; content.map.spawn = content.map.exit
        var simulation = GameSimulation(content: content)
        for _ in 0..<30 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.outcome, .playing)
        content.map.relics = [RelicDefinition(id: "test", x: content.map.exit.x, y: content.map.exit.y, value: 750)]
        simulation = GameSimulation(content: content)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.score, 750)
        XCTAssertEqual(simulation.state.outcome, .playing)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.outcome, .escaped)
        XCTAssertEqual(simulation.state.stars, 3)
        let endTick = simulation.state.tick
        simulation.tick(input: PlayerInput(direction: Vector2(1, 0)))
        XCTAssertEqual(simulation.state.tick, endTick)
    }

    func testExposureThresholdCaptureInvulnerabilityAndSecondStrike() throws {
        var content = try fixture()
        content.map.spawn = Cell(x: 9, y: 3)
        content.map.sentinels[0].patrol = [Cell(x: 8, y: 3)]
        content.configuration.guardSpeed = 0; content.configuration.guardChaseSpeed = 0
        content.configuration.captureRange = 1.1 // Isolate exposure/strike timing from pursuit distance.
        var simulation = GameSimulation(content: content)
        for _ in 0..<17 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.strikes, 0)
        simulation.tick(input: PlayerInput())
        XCTAssertEqual(simulation.state.strikes, 1)
        XCTAssertEqual(simulation.state.invulnerableTicks, 60)
        XCTAssertEqual(simulation.state.outcome, .playing)
        for _ in 0..<59 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.strikes, 1)
        for _ in 0..<18 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.strikes, 2)
        XCTAssertEqual(simulation.state.outcome, .captured)
        XCTAssertEqual(simulation.state.stars, 0)
    }

    func testExposureResetsAndCaptureDropsLatestToken() throws {
        var content = try fixture()
        content.map.spawn = Cell(x: 9, y: 3)
        content.map.sentinels[0].patrol = [Cell(x: 8, y: 3)]
        content.configuration.guardSpeed = 0; content.configuration.guardChaseSpeed = 0
        content.configuration.captureRange = 1.1 // Isolate exposure/strike timing from pursuit distance.
        content.map.relics = [RelicDefinition(id: "test", x: 9, y: 3, value: 500)]
        var simulation = GameSimulation(content: content)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.score, 500)
        for _ in 0..<6 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.score, 0)
        XCTAssertTrue(simulation.state.collected.isEmpty)
        XCTAssertEqual(simulation.state.exposure, 0)
        simulation.restart()
        XCTAssertEqual(simulation.state.exposure, 0)
        XCTAssertTrue(simulation.state.sentinels.allSatisfy { $0.lastKnownPosition == nil })
    }

    func testTimeoutAndRestartResetAllMissionState() throws {
        var content = try fixture(); content.mission.timeLimitSeconds = 1
        var simulation = GameSimulation(content: content)
        for _ in 0..<30 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.outcome, .timedOut)
        XCTAssertEqual(simulation.state.remainingSeconds, 0)
        XCTAssertEqual(simulation.state.stars, 0)
        simulation.restart()
        XCTAssertEqual(simulation.state.tick, 0)
        XCTAssertEqual(simulation.state.remainingTicks, 30)
        XCTAssertEqual(simulation.state.outcome, .playing)
        XCTAssertTrue(simulation.state.collected.isEmpty)
        XCTAssertEqual(simulation.state.strikes, 0)
        XCTAssertEqual(simulation.state.player, content.map.spawn.center)
    }

    func testClockProducesSameSimulationAcrossRenderRates() throws {
        var sixty = GameSimulation(content: try fixture())
        var thirty = sixty
        var sixtyClock = FixedStepClock(); var thirtyClock = FixedStepClock()
        for _ in 0..<120 { sixtyClock.advance(elapsed: 1.0 / 60) { sixty.tick(input: PlayerInput(direction: Vector2(1, 0))) } }
        for _ in 0..<60 { thirtyClock.advance(elapsed: 1.0 / 30) { thirty.tick(input: PlayerInput(direction: Vector2(1, 0))) } }
        XCTAssertEqual(sixty.state.tick, 60)
        XCTAssertEqual(sixty.state.player, thirty.state.player)
        XCTAssertEqual(sixty.state.sentinels[0].position, thirty.state.sentinels[0].position)
        sixtyClock.reset()
        var steps = 0
        sixtyClock.advance(elapsed: 100) { steps += 1 }
        XCTAssertLessThanOrEqual(steps, 8)
    }

    func testSeededRandomIsReproducible() {
        var a = SeededRandom(seed: 42); var b = SeededRandom(seed: 42); var c = SeededRandom(seed: 43)
        let values = (0..<20).map { _ in a.next() }
        XCTAssertEqual(values, (0..<20).map { _ in b.next() })
        XCTAssertNotEqual(values, (0..<20).map { _ in c.next() })
    }

    /// Play the supplied museum using only authoritative movement and held interaction.
    func testRealMuseumCanBeWonWithOnlyMovementAndInteraction() throws {
        var simulation = GameSimulation(content: try fixture())
        let destination = Cell(x: 12, y: 7)
        func travel(to goal: Cell, simulation: inout GameSimulation) {
            var budget = 2500
            while simulation.state.player.distance(to: goal.center) > 0.05 && simulation.state.outcome == .playing && budget > 0 {
                let path = Navigation.path(from: simulation.state.player.cell, to: goal, in: simulation.content.map)
                let strikes = simulation.state.strikes
                for next in path.isEmpty ? [goal] : path {
                    while simulation.state.player.distance(to: next.center) > 0.05 && simulation.state.strikes == strikes && simulation.state.outcome == .playing && budget > 0 {
                        let delta = next.center - simulation.state.player
                        simulation.tick(input: PlayerInput(direction: delta.length < 0.05 ? delta * 20 : delta.normalized, sneak: true))
                        budget -= 1
                    }
                    if simulation.state.strikes != strikes || simulation.state.outcome != .playing { break }
                }
            }
            XCTAssertGreaterThan(budget, 0)
        }
        for waypoint in [Cell(x: 3, y: 6), Cell(x: 4, y: 6), Cell(x: 4, y: 9), Cell(x: 12, y: 9)] {
            travel(to: waypoint, simulation: &simulation)
        }
        travel(to: destination, simulation: &simulation)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertGreaterThanOrEqual(simulation.state.score, 500)
        travel(to: simulation.content.map.exit, simulation: &simulation)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.outcome, .escaped)
    }
}
