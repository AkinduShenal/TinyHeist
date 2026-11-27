import XCTest
#if SWIFT_PACKAGE
@testable import GameCore
#else
@testable import TinyHeist
#endif

final class MissionSystemsTests: XCTestCase {
    private var dataDirectory: URL {
        #if SWIFT_PACKAGE
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("GameData")
        #else
        return Bundle.main.bundleURL.appendingPathComponent("GameData")
        #endif
    }
    private func content(kind: PuzzleKind = .switches, required: Bool = true, sabotage: SabotageKind? = nil) -> GameContent {
        var content = StealthTests().arena()
        let solution = kind == .sequence ? [2, 0, 3] : kind == .dial ? [3] : [1, 0, 1, 0]
        content.map.mechanics = MissionMechanics(tasks: [TaskDefinition(id: "task", title: "Test mechanism", kind: kind, cell: Cell(x: 3, y: 3), solution: solution)], tasksRequired: required,
                                               passages: [PassageDefinition(id: "passage", name: "Test passage", a: Cell(x: 2, y: 5), b: Cell(x: 9, y: 7))],
                                               sabotages: sabotage.map { [SabotageDefinition(kind: $0, atSecond: 1, duration: 3, console: Cell(x: 4, y: 3))] } ?? [])
        return content
    }
    private func approach(_ simulation: inout GameSimulation) {
        for _ in 0..<5 { simulation.tick(input: PlayerInput(direction: Vector2(1, 0), sneak: true)) }
    }
    private func choice(_ value: Int, id: String = "task", simulation: inout GameSimulation) {
        simulation.tick(input: PlayerInput(puzzle: PuzzleCommand(id: id, choice: value)))
    }

    func testSequenceMistakesResetAndCompletionRewardCannotBeRepeated() {
        var simulation = GameSimulation(content: content(kind: .sequence))
        approach(&simulation)
        choice(2, simulation: &simulation)
        choice(1, simulation: &simulation)
        XCTAssertEqual(simulation.state.world.puzzles["task"]?.step, 0)
        XCTAssertEqual(simulation.state.world.puzzles["task"]?.mistakes, 1)
        for value in [2, 0, 3] { choice(value, simulation: &simulation) }
        XCTAssertEqual(simulation.state.world.completedTasks, 1)
        XCTAssertEqual(simulation.state.remainingTicks, simulation.content.mission.timeLimitSeconds * 30)
        XCTAssertEqual(simulation.state.events, [.taskCompleted("task")])
        XCTAssertEqual(simulation.state.score, 0)
        choice(3, simulation: &simulation)
        XCTAssertTrue(simulation.state.events.isEmpty)
        XCTAssertEqual(simulation.state.remainingTicks, simulation.content.mission.timeLimitSeconds * 30 - 1)
        XCTAssertEqual(simulation.state.world.completedTasks, 1)
    }

    func testSwitchPuzzleUsesActualTogglePatternAndRejectsInvalidButtons() {
        var simulation = GameSimulation(content: content())
        approach(&simulation)
        choice(99, simulation: &simulation)
        XCTAssertNil(simulation.state.world.puzzles["task"])
        for value in [0, 1, 2] { choice(value, simulation: &simulation) }
        XCTAssertEqual(simulation.state.world.completedTasks, 0)
        choice(1, simulation: &simulation)
        XCTAssertEqual(simulation.state.world.puzzles["task"]?.switches, 5)
        XCTAssertEqual(simulation.state.world.completedTasks, 1)
    }

    func testDialNeedsAlignmentAndExplicitLock() {
        var simulation = GameSimulation(content: content(kind: .dial))
        approach(&simulation)
        choice(2, simulation: &simulation)
        XCTAssertEqual(simulation.state.world.puzzles["task"]?.mistakes, 1)
        choice(0, simulation: &simulation)
        XCTAssertEqual(simulation.state.world.puzzles["task"]?.dial, 3)
        XCTAssertEqual(simulation.state.world.completedTasks, 0)
        choice(2, simulation: &simulation)
        XCTAssertEqual(simulation.state.world.completedTasks, 1)
    }

    func testRemoteAndDashPuzzleCommandsCannotCompleteTasks() {
        var simulation = GameSimulation(content: content())
        for value in [0, 2] { choice(value, simulation: &simulation) }
        XCTAssertTrue(simulation.state.world.puzzles.isEmpty)
        approach(&simulation)
        simulation.tick(input: PlayerInput(direction: Vector2(1, 0), dash: true, puzzle: PuzzleCommand(id: "task", choice: 0)))
        XCTAssertTrue(simulation.state.world.puzzles.isEmpty)
        XCTAssertNil(MissionSystems.nearbyPuzzle(state: simulation.state, content: simulation.content))
        choice(0, id: "unknown", simulation: &simulation)
        XCTAssertTrue(simulation.state.world.puzzles.isEmpty)
    }

    func testFinalBlockedDashTickCannotUseATaskOrPassage() {
        for passage in [false, true] {
            var content = content(required: false)
            var row = Array(content.map.tiles[3]); row[4] = "#"; content.map.tiles[3] = String(row)
            if passage {
                content.map.mechanics?.tasks = []
                content.map.mechanics?.passages[0].a = Cell(x: 3, y: 3)
            }
            var simulation = GameSimulation(content: content)
            for _ in 0..<11 { simulation.tick(input: PlayerInput(direction: Vector2(1, 0), dash: true)) }
            XCTAssertEqual(simulation.state.dashTicksRemaining, 1)
            simulation.tick(input: PlayerInput(passage: passage, puzzle: passage ? nil : PuzzleCommand(id: "task", choice: 0)))
            XCTAssertEqual(simulation.state.dashTicksRemaining, 0)
            XCTAssertEqual(simulation.state.movement, .still, "The wall stops movement on the last dash tick.")
            XCTAssertTrue(simulation.state.world.puzzles.isEmpty)
            XCTAssertEqual(simulation.state.world.passagesUsed, 0)
            simulation.tick(input: PlayerInput())
            simulation.tick(input: PlayerInput(passage: passage, puzzle: passage ? nil : PuzzleCommand(id: "task", choice: 0)))
            if passage { XCTAssertEqual(simulation.state.world.passagesUsed, 1) }
            else { XCTAssertEqual(simulation.state.world.puzzles["task"]?.switches, 1) }
        }
    }

    func testRequiredTasksGateExitWhileClassicSideTasksStayOptional() {
        for required in [true, false] {
            var content = content(required: required); content.map.exit = content.map.spawn
            var simulation = GameSimulation(content: content)
            for _ in 0..<24 { simulation.tick(input: PlayerInput(interact: true)) }
            XCTAssertEqual(simulation.state.score, 100)
            if required {
                XCTAssertEqual(simulation.state.outcome, .playing)
                approach(&simulation)
                for value in [0, 2] { choice(value, simulation: &simulation) }
                for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
            }
            XCTAssertEqual(simulation.state.outcome, .escaped)
            XCTAssertEqual(simulation.state.stars, 3)
        }
    }

    func testBlackoutStartsOnTimeReducesVisionThenExpiresOnce() {
        var simulation = GameSimulation(content: content(sabotage: .blackout))
        for _ in 0..<29 { simulation.tick(input: PlayerInput()) }
        XCTAssertNil(simulation.state.world.sabotage)
        simulation.tick(input: PlayerInput())
        XCTAssertEqual(simulation.state.events, [.sabotageStarted(.blackout)])
        XCTAssertEqual(simulation.state.world.sabotage?.remainingTicks, 90)
        XCTAssertEqual(simulation.perceptionTuning.visionRange, simulation.content.configuration.visionRange * 0.6)
        for _ in 0..<89 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.world.sabotage?.remainingTicks, 1)
        simulation.tick(input: PlayerInput())
        XCTAssertNil(simulation.state.world.sabotage)
        XCTAssertEqual(simulation.state.events, [.sabotageEnded])
        XCTAssertEqual(simulation.perceptionTuning.visionRange, simulation.content.configuration.visionRange)
        for _ in 0..<100 { simulation.tick(input: PlayerInput()) }
        XCTAssertNil(simulation.state.world.sabotage)
        XCTAssertEqual(simulation.state.world.triggeredSabotages, [0])
    }

    func testRepairRequiresConsoleProximityAndEndsTheActualSabotage() {
        var simulation = GameSimulation(content: content(sabotage: .blackout))
        for _ in 0..<30 { simulation.tick(input: PlayerInput()) }
        for value in [0, 2, 3] { choice(value, id: "__repair", simulation: &simulation) }
        XCTAssertEqual(simulation.state.world.repair.switches, 0)
        for _ in 0..<27 { simulation.tick(input: PlayerInput(direction: Vector2(1, 0), sneak: true)) }
        for value in [0, 2, 3] { choice(value, id: "__repair", simulation: &simulation) }
        XCTAssertNil(simulation.state.world.sabotage)
        XCTAssertEqual(simulation.state.world.repairs, 1)
        XCTAssertEqual(simulation.state.world.completedTasks, 0)
        XCTAssertTrue(simulation.state.events.contains(.sabotageEnded))
        XCTAssertEqual(simulation.state.score, 0)
    }

    func testExitSealBlocksAnOtherwiseEligibleExtractionUntilItExpires() {
        var content = content(required: false, sabotage: .exitSeal); content.map.exit = content.map.spawn
        var simulation = GameSimulation(content: content)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        for _ in 12..<30 { simulation.tick(input: PlayerInput()) }
        XCTAssertFalse(simulation.canExtract)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.outcome, .playing)
        for _ in 0..<78 { simulation.tick(input: PlayerInput()) }
        XCTAssertTrue(simulation.canExtract)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.outcome, .escaped)
    }

    func testPassageIsInstantNoisyAndCannotBounceFromAHeldInput() {
        var simulation = GameSimulation(content: content())
        for _ in 0..<40 { simulation.tick(input: PlayerInput(direction: Vector2(0, 1), sneak: true)) }
        let source = simulation.state.player
        simulation.tick(input: PlayerInput(passage: true))
        XCTAssertEqual(simulation.state.player, Cell(x: 9, y: 7).center)
        XCTAssertEqual(simulation.state.world.passageCooldownTicks, 90)
        XCTAssertEqual(simulation.state.world.passagesUsed, 1)
        XCTAssertEqual(simulation.state.noises.map(\.position), [source, simulation.state.player])
        XCTAssertTrue(simulation.state.noises.allSatisfy { $0.radius == 3 })
        XCTAssertEqual(simulation.state.score, 0)
        for _ in 0..<100 { simulation.tick(input: PlayerInput(passage: true)) }
        XCTAssertEqual(simulation.state.world.passagesUsed, 1)
        simulation.tick(input: PlayerInput())
        simulation.tick(input: PlayerInput(passage: true))
        XCTAssertEqual(simulation.state.player, Cell(x: 2, y: 5).center)
        XCTAssertEqual(simulation.state.world.passagesUsed, 2)
        XCTAssertTrue(Collision.canOccupy(simulation.state.player, radius: 0.22, map: simulation.content.map))
    }

    func testMissedPassagePressCannotArmAFutureTeleportAndEchoHistoryResets() throws {
        var simulation = GameSimulation(content: content(), operative: .echo)
        simulation.tick(input: PlayerInput(passage: true))
        for _ in 0..<40 { simulation.tick(input: PlayerInput(direction: Vector2(0, 1), sneak: true, passage: true)) }
        XCTAssertEqual(simulation.state.world.passagesUsed, 0)
        simulation.tick(input: PlayerInput())
        simulation.tick(input: PlayerInput(passage: true))
        simulation.tick(input: PlayerInput(ability: true))
        let trace = try XCTUnwrap(simulation.state.decoy?.trace)
        XCTAssertTrue(trace.allSatisfy { $0 == Cell(x: 9, y: 7).center })
        XCTAssertEqual(simulation.state.world.passagesUsed, 1)
    }

    func testRestartClearsTasksSabotageAndPassageState() {
        var simulation = GameSimulation(content: content(sabotage: .blackout))
        approach(&simulation)
        for value in [0, 2] { choice(value, simulation: &simulation) }
        for _ in 0..<30 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.world.completedTasks, 1)
        XCTAssertNotNil(simulation.state.world.sabotage)
        simulation.restart()
        XCTAssertTrue(simulation.state.world.puzzles.isEmpty)
        XCTAssertNil(simulation.state.world.sabotage)
        XCTAssertTrue(simulation.state.world.triggeredSabotages.isEmpty)
        XCTAssertEqual(simulation.state.world.passagesUsed, 0)
        XCTAssertEqual(simulation.state.world.passageCooldownTicks, 0)
    }

    func testMalformedTasksPassagesAndSabotageAreRejected() throws {
        let valid = content(sabotage: .blackout)
        try MapValidator.validate(valid.map, mission: valid.mission)
        var invalid = valid
        invalid.map.mechanics?.tasks[0].solution = [1]
        XCTAssertThrowsError(try MapValidator.validate(invalid.map, mission: invalid.mission))
        invalid = valid; invalid.map.mechanics?.passages[0].b = Cell(x: 0, y: 0)
        XCTAssertThrowsError(try MapValidator.validate(invalid.map, mission: invalid.mission))
        invalid = valid; invalid.map.mechanics?.passages[0].a = Cell(x: 3, y: 3)
        XCTAssertThrowsError(try MapValidator.validate(invalid.map, mission: invalid.mission))
        invalid = valid; invalid.map.mechanics?.tasks[0].id = "__repair"
        XCTAssertThrowsError(try MapValidator.validate(invalid.map, mission: invalid.mission))
        invalid = valid; invalid.map.mechanics?.sabotages[0].duration = 0
        XCTAssertThrowsError(try MapValidator.validate(invalid.map, mission: invalid.mission))
        invalid = valid; invalid.map.mechanics?.tasks = []
        XCTAssertThrowsError(try MapValidator.validate(invalid.map, mission: invalid.mission))
    }

    func testRandomMapSelectionIsReproducibleCoversAllMapsAndAvoidsRepeats() throws {
        let campaign = try Campaign.load(directory: dataDirectory)
        var random = SeededRandom(seed: 42); var second = SeededRandom(seed: 42)
        var previous: String?; var seen: Set<String> = []
        for _ in 0..<200 {
            let next = try XCTUnwrap(campaign.randomLevel(using: &random, avoiding: previous))
            XCTAssertEqual(next.id, campaign.randomLevel(using: &second, avoiding: previous)?.id)
            XCTAssertNotEqual(next.id, previous)
            XCTAssertTrue(CampaignProgress().isUnlocked(next.id, in: campaign))
            previous = next.id; seen.insert(next.id)
        }
        XCTAssertEqual(seen, Set(campaign.levels.map(\.id)))
        XCTAssertNil(Campaign(levels: []).randomLevel(using: &random))
        XCTAssertEqual(Campaign(levels: [campaign.levels[0]]).randomLevel(using: &random, avoiding: campaign.levels[0].id)?.id, campaign.levels[0].id)
    }

    func testAllNewMapsCanBeWonWithRealTasksPassagesLootAndActiveGuards() throws {
        let campaign = try Campaign.load(directory: dataDirectory)
        let routes: [[Cell]] = [
            [Cell(x: 4,y: 2), Cell(x: 2,y: 5), Cell(x: 6,y: 9), Cell(x: 12,y: 10), Cell(x: 12,y: 11), Cell(x: 3,y: 11), Cell(x: 21,y: 16), Cell(x: 22,y: 16)],
            [Cell(x: 4,y: 2), Cell(x: 2,y: 5), Cell(x: 6,y: 11), Cell(x: 14,y: 11), Cell(x: 15,y: 12), Cell(x: 3,y: 12), Cell(x: 23,y: 17), Cell(x: 24,y: 17)],
            [Cell(x: 4,y: 2), Cell(x: 2,y: 5), Cell(x: 6,y: 10), Cell(x: 14,y: 9), Cell(x: 15,y: 10), Cell(x: 3,y: 10), Cell(x: 25,y: 15), Cell(x: 26,y: 16)]
        ]
        for (index, level) in campaign.levels.dropFirst(2).enumerated() {
            for operative in Operative.allCases {
                var simulation = GameSimulation(content: level.content, operative: operative)
                for goal in routes[index] {
                    travel(to: goal, simulation: &simulation)
                    if let task = MissionSystems.nearbyPuzzle(state: simulation.state, content: simulation.content), task.id != "__repair" {
                        switch task.kind {
                        case .sequence: for value in task.solution { choice(value, id: task.id, simulation: &simulation) }
                        case .switches: for value in 0..<4 where task.solution[value] == 1 { choice(value, id: task.id, simulation: &simulation) }
                        case .dial:
                            for _ in 0..<task.solution[0] { choice(1, id: task.id, simulation: &simulation) }
                            choice(2, id: task.id, simulation: &simulation)
                        }
                    }
                    if simulation.nearbyRelic != nil { for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) } }
                    if MissionSystems.nearbyPassage(state: simulation.state, content: simulation.content) != nil { simulation.tick(input: PlayerInput(passage: true)) }
                }
                travel(to: level.content.map.exit, simulation: &simulation)
                for _ in 0..<1400 where MissionSystems.activeKind(state: simulation.state, content: simulation.content) == .exitSeal { simulation.tick(input: PlayerInput()) }
                for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
                XCTAssertEqual(simulation.state.world.completedTasks, 3, level.id)
                XCTAssertEqual(simulation.state.world.passagesUsed, 1, level.id)
                XCTAssertGreaterThanOrEqual(simulation.state.score, level.content.mission.lootQuota, level.id)
                XCTAssertEqual(simulation.state.strikes, 0, level.id)
                XCTAssertEqual(simulation.state.outcome, .escaped, "\(operative.name) on \(level.id)")
            }
        }
    }

    private func travel(to goal: Cell, simulation: inout GameSimulation) {
        let path = Navigation.path(from: simulation.state.player.cell, to: goal, in: simulation.content.map)
        for next in path.isEmpty ? [goal] : path {
            var budget = 300
            while simulation.state.player.distance(to: next.center) > 0.05 && simulation.state.outcome == .playing && budget > 0 {
                let delta = next.center - simulation.state.player
                simulation.tick(input: PlayerInput(direction: delta.normalized, sneak: true)); budget -= 1
            }
            XCTAssertGreaterThan(budget, 0, simulation.content.map.name)
        }
        XCTAssertEqual(simulation.state.outcome, .playing, simulation.content.map.name)
        XCTAssertLessThan(simulation.state.player.distance(to: goal.center), 0.08)
    }
}
