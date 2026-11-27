import XCTest
#if SWIFT_PACKAGE
@testable import GameCore
#else
@testable import TinyHeist
#endif

final class CooperativeTests: XCTestCase {
    private var crew: [OnlineMember] { [OnlineMember(id: "a", name: "Shade", operative: .shade), OnlineMember(id: "b", name: "Runner", operative: .runner)] }
    private func arena() -> GameContent { StealthTests().arena() }
    private func player(_ id: String, in game: inout CooperativeGame) throws -> CooperativePlayerSnapshot { try XCTUnwrap(game.snapshot().players.first { $0.id == id }) }

    func testCoopMovementAndDashMatchSoloRulesWithoutMultiplyingTime() throws {
        let content = arena(); var solo = GameSimulation(content: content)
        var game = try CooperativeGame(content: content, members: crew)
        for tick in 0..<180 {
            let input = PlayerInput(direction: Vector2(1, 0), sneak: tick > 40, dash: tick == 30)
            solo.tick(input: input); game.tick(inputs: ["a": input])
            let actor = try player("a", in: &game)
            XCTAssertEqual(actor.state.player, solo.state.player)
            XCTAssertEqual(actor.state.dashCharges, solo.state.dashCharges)
            XCTAssertEqual(actor.state.dashCooldownTicks, solo.state.dashCooldownTicks)
        }
        XCTAssertEqual(game.world.tick, 180)
        XCTAssertEqual(game.world.remainingTicks, content.mission.timeLimitSeconds * 30 - 180)
    }

    func testSimultaneousRelicClaimsAwardOnlyOnceAndTeammateCanExtract() throws {
        var content = arena(); content.map.exit = Cell(x: 4, y: 3)
        var game = try CooperativeGame(content: content, members: crew)
        for _ in 0..<10 { game.tick(inputs: ["b": PlayerInput(direction: Vector2(0, 1))]) }
        for _ in 0..<12 { game.tick(inputs: ["a": PlayerInput(interact: true), "b": PlayerInput(interact: true)]) }
        XCTAssertEqual(game.world.score, 100)
        XCTAssertEqual(game.world.collected, ["r"])
        XCTAssertEqual(try player("a", in: &game).state.score, 100)
        XCTAssertEqual(try player("b", in: &game).state.score, 0)
        for _ in 0..<20 { game.tick(inputs: ["b": PlayerInput(direction: Vector2(1, 0))]) }
        for _ in 0..<12 { game.tick(inputs: ["b": PlayerInput(interact: true)]) }
        XCTAssertEqual(game.world.outcome, .escaped, "A teammate without personal loot can extract the shared quota.")
        XCTAssertEqual(game.world.stars, 3)
    }

    func testDroppingAPlayerRestoresTheirCarriedRelics() throws {
        var game = try CooperativeGame(content: arena(), members: crew)
        for _ in 0..<12 { game.tick(inputs: ["a": PlayerInput(interact: true)]) }
        XCTAssertEqual(game.world.score, 100)
        game.removePlayer("a")
        XCTAssertEqual(game.world.score, 0)
        XCTAssertTrue(game.world.collected.isEmpty)
        XCTAssertEqual(game.snapshot().players.map(\.id), ["b"])
        XCTAssertEqual(game.world.outcome, .playing)
    }

    func testSharedTaskProgressAndSabotageAdvanceOncePerHostTick() throws {
        var content = arena()
        content.map.mechanics = MissionMechanics(tasks: [TaskDefinition(id: "power", title: "Power", kind: .switches, cell: Cell(x: 3, y: 3), solution: [1,0,1,0])], tasksRequired: true, passages: [], sabotages: [SabotageDefinition(kind: .blackout, atSecond: 1, duration: 18, console: Cell(x: 6,y: 3))])
        var game = try CooperativeGame(content: content, members: crew)
        for tick in 0..<15 {
            game.tick(inputs: ["a": PlayerInput(direction: tick < 5 ? Vector2(1,0) : .zero, sneak: true), "b": PlayerInput(direction: tick < 10 ? Vector2(0,1) : Vector2(1,0), sneak: tick >= 10)])
        }
        for _ in 0..<300 { game.tick(inputs: [:]) }
        game.tick(inputs: ["a": PlayerInput(puzzle: PuzzleCommand(id: "power", choice: 0))])
        let before = game.world.remainingTicks
        game.tick(inputs: ["b": PlayerInput(puzzle: PuzzleCommand(id: "power", choice: 2))])
        XCTAssertEqual(game.world.world.completedTasks, 1)
        XCTAssertEqual(game.world.remainingTicks, before - 1 + 180)
        XCTAssertEqual(game.world.world.sabotage?.remainingTicks, 540 - (game.world.tick - 30))
        game.tick(inputs: ["a": PlayerInput(puzzle: PuzzleCommand(id: "power", choice: 0)), "b": PlayerInput(puzzle: PuzzleCommand(id: "power", choice: 2))])
        XCTAssertEqual(game.world.world.completedTasks, 1)
        XCTAssertEqual(game.world.remainingTicks, before - 2 + 180)
    }

    func testPassageRechargeBelongsToEachPlayer() throws {
        var content = arena()
        content.map.mechanics = MissionMechanics(tasks: [], tasksRequired: false, passages: [PassageDefinition(id: "p", name: "Passage", a: Cell(x: 2,y: 4), b: Cell(x: 9,y: 7))], sabotages: [])
        var game = try CooperativeGame(content: content, members: crew)
        for tick in 0..<25 { game.tick(inputs: ["a": PlayerInput(direction: tick < 5 ? Vector2(0,1) : .zero, sneak: true), "b": PlayerInput(direction: Vector2(0,1), sneak: true)]) }
        game.tick(inputs: ["a": PlayerInput(passage: true), "b": PlayerInput(passage: true)])
        for id in ["a","b"] {
            let actor = try player(id, in: &game)
            XCTAssertEqual(actor.state.player, Cell(x: 9,y: 7).center)
            XCTAssertEqual(actor.state.world.passageCooldownTicks, 90)
        }
        game.tick(inputs: [:])
        XCTAssertEqual(try player("a", in: &game).state.world.passageCooldownTicks, 89)
    }

    func testAllCapturedPlayersEndTheTeamMission() throws {
        var content = StealthTests().arena(guards: true)
        content.configuration.guardSpeed = 0; content.configuration.guardChaseSpeed = 0
        var game = try CooperativeGame(content: content, members: crew)
        for _ in 0..<500 where game.world.outcome == .playing {
            let snapshot = game.snapshot(); let guardPosition = snapshot.world.sentinels[0].position
            game.tick(inputs: Dictionary(uniqueKeysWithValues: snapshot.players.map { ($0.id, PlayerInput(direction: (guardPosition - $0.state.player).normalized)) }))
        }
        XCTAssertEqual(game.world.outcome, .captured)
        XCTAssertTrue(game.snapshot().players.allSatisfy { $0.state.strikes == 2 })
    }

    func testTimeoutWinsBeforeAnExtractionOnTheFinalTick() throws {
        var content = arena(); content.map.exit = content.map.spawn; content.mission.timeLimitSeconds = 1
        var game = try CooperativeGame(content: content, members: crew)
        for _ in 0..<12 { game.tick(inputs: ["a": PlayerInput(interact: true)]) }
        for _ in 12..<29 { game.tick(inputs: [:]) }
        game.tick(inputs: ["a": PlayerInput(interact: true)])
        XCTAssertEqual(game.world.outcome, .timedOut)
        XCTAssertEqual(game.world.remainingTicks, 0)
    }

    func testMalformedCrewAndInjectedClientPositionsCannotBecomeAuthority() throws {
        XCTAssertThrowsError(try CooperativeGame(content: arena(), members: [crew[0]]))
        XCTAssertThrowsError(try CooperativeGame(content: arena(), members: [crew[0],crew[0]]))
        var game = try CooperativeGame(content: arena(), members: crew)
        let bad = Data("{\"direction\":{\"x\":999,\"y\":0},\"interact\":false,\"sneak\":false,\"dash\":false,\"ability\":false,\"takedown\":false,\"passage\":false,\"score\":99999,\"position\":{\"x\":10,\"y\":8}}".utf8)
        let input = try JSONDecoder().decode(PlayerInput.self, from: bad)
        game.tick(inputs: ["a": input, "unknown": input])
        XCTAssertEqual(try player("a", in: &game).state.player.x, 2.6, accuracy: 0.001)
        XCTAssertEqual(game.world.score, 0)
        XCTAssertEqual(game.snapshot().players.count, 2)
    }

    func testWireSnapshotIsBoundedAndDoesNotSendReplayHistory() throws {
        var crew = crew; crew += [OnlineMember(id: "c", name: "Echo", operative: .echo), OnlineMember(id: "d", name: "Fourth", operative: .echo)]
        var game = try CooperativeGame(content: arena(), members: crew)
        for _ in 0..<60 { game.tick(inputs: [:]) }
        game.tick(inputs: ["c": PlayerInput(ability: true), "d": PlayerInput(ability: true)])
        let snapshot = game.snapshot(); let data = try JSONEncoder().encode(snapshot)
        XCTAssertLessThan(data.count, 32_000)
        let decoded = try JSONDecoder().decode(CooperativeSnapshot.self, from: data)
        XCTAssertEqual(decoded.players.count, 4)
        XCTAssertTrue(decoded.players.compactMap(\.state.decoy).allSatisfy { $0.trace.isEmpty })
        XCTAssertEqual(decoded.world.tick, 61)
    }
}
