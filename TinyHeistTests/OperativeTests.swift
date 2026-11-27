import XCTest
#if SWIFT_PACKAGE
@testable import GameCore
#else
@testable import TinyHeist
#endif

final class OperativeTests: XCTestCase {
    private func arena(guards: Bool = false) -> GameContent {
        var content = StealthTests().arena(guards: guards)
        content.configuration.guardSpeed = 0
        content.configuration.guardChaseSpeed = 0
        return content
    }

    private func approach(_ simulation: inout GameSimulation) {
        for _ in 0..<5 { simulation.tick(input: PlayerInput(direction: Vector2(1, 0), sneak: true)) }
    }

    func testTakedownRequiresCloseBehindUnawareGuardAndFiresInOneTick() throws {
        var simulation = GameSimulation(content: arena(guards: true))
        XCTAssertNil(simulation.nearbyTakedownTarget, "One tile is too far away.")
        approach(&simulation)
        XCTAssertEqual(simulation.nearbyTakedownTarget?.id, "g")
        simulation.tick(input: PlayerInput(takedown: true))
        XCTAssertEqual(simulation.state.sentinels[0].disabledTicks, 450)
        XCTAssertEqual(simulation.state.sentinels[0].mode, .disabled)
        XCTAssertEqual(simulation.state.takedownCooldownTicks, 600)
        XCTAssertEqual(simulation.state.takedownCount, 1)
        XCTAssertEqual(simulation.state.events, [.guardDown("g")])
        XCTAssertEqual(simulation.state.score, 0, "Takedowns cannot collect relics or award loot.")
        XCTAssertNil(simulation.nearbyTakedownTarget)

        var front = arena(guards: true)
        front.map.spawn = Cell(x: 4, y: 3)
        var observed = GameSimulation(content: front)
        for _ in 0..<5 { observed.tick(input: PlayerInput(direction: Vector2(-1, 0), sneak: true, takedown: true)) }
        XCTAssertNil(observed.nearbyTakedownTarget)
        XCTAssertEqual(observed.state.takedownCount, 0)
        XCTAssertGreaterThan(observed.state.exposure, 0)

        var dashing = GameSimulation(content: arena(guards: true))
        dashing.tick(input: PlayerInput(direction: Vector2(1, 0), dash: true, takedown: true))
        XCTAssertNil(dashing.nearbyTakedownTarget)
        XCTAssertEqual(dashing.state.interactionTicks, 0)
    }

    func testInstantTakedownKeepsFullFifteenSecondRecoveryAndCooldown() {
        var simulation = GameSimulation(content: arena(guards: true))
        approach(&simulation)
        simulation.tick(input: PlayerInput(takedown: true))
        let restingPosition = simulation.state.sentinels[0].position
        for _ in 0..<449 {
            simulation.tick(input: PlayerInput())
            XCTAssertEqual(simulation.state.sentinels[0].mode, .disabled)
            XCTAssertEqual(simulation.state.sentinels[0].position, restingPosition)
            XCTAssertEqual(simulation.state.strikes, 0)
            XCTAssertEqual(simulation.state.exposure, 0)
        }
        simulation.tick(input: PlayerInput())
        XCTAssertEqual(simulation.state.sentinels[0].disabledTicks, 0)
        XCTAssertEqual(simulation.state.sentinels[0].mode, .search)
        XCTAssertTrue(simulation.state.events.contains(.guardRecovered("g")))
        XCTAssertEqual(simulation.state.takedownCooldownTicks, 150)
        simulation.restart()
        XCTAssertEqual(simulation.state.takedownCount, 0)
        XCTAssertEqual(simulation.state.sentinels[0].disabledTicks, 0)
    }

    func testShadeTakedownIsSilentOtherOperativesCreateAClue() {
        for operative in Operative.allCases {
            var simulation = GameSimulation(content: arena(guards: true), operative: operative)
            approach(&simulation)
            simulation.tick(input: PlayerInput(takedown: true))
            XCTAssertEqual(simulation.state.takedownCount, 1)
            XCTAssertEqual(simulation.state.takedownCooldownTicks, operative == .shade ? 600 : 750)
            if operative == .shade { XCTAssertTrue(simulation.state.noises.isEmpty) }
            else {
                XCTAssertEqual(simulation.state.noises.last?.radius, 5)
                XCTAssertEqual(simulation.state.noises.last?.position, simulation.state.sentinels[0].position)
            }
        }
    }

    func testTapCatchesMovingGuardBeforeTheyStepOutOfRange() {
        var content = arena(guards: true)
        content.map.sentinels[0].patrol.append(Cell(x: 8, y: 3))
        content.configuration.guardSpeed = 1.2
        var simulation = GameSimulation(content: content)
        for _ in 0..<3 { simulation.tick(input: PlayerInput(direction: Vector2(1, 0))) }
        let target = simulation.state.sentinels[0]
        XCTAssertEqual(simulation.state.player.distance(to: target.position), 0.82, accuracy: 0.001)
        XCTAssertNotNil(simulation.nearbyTakedownTarget)
        // One more patrol step would put this target beyond the 0.85-tile reach.
        simulation.tick(input: PlayerInput(takedown: true))
        XCTAssertEqual(simulation.state.events, [.guardDown("g")])
        XCTAssertEqual(simulation.state.sentinels[0].position, target.position)
        XCTAssertEqual(simulation.state.sentinels[0].disabledTicks, 450)
        XCTAssertEqual(simulation.state.interactionTicks, 0)
    }

    func testMissedTapIsNotHeldOrBufferedUntilAGuardComesInRange() {
        var simulation = GameSimulation(content: arena(guards: true))
        simulation.tick(input: PlayerInput(takedown: true))
        XCTAssertEqual(simulation.state.takedownCount, 0)
        for _ in 0..<5 { simulation.tick(input: PlayerInput(direction: Vector2(1, 0), sneak: true, takedown: true)) }
        XCTAssertNotNil(simulation.nearbyTakedownTarget)
        XCTAssertEqual(simulation.state.takedownCount, 0)
        simulation.tick(input: PlayerInput())
        simulation.tick(input: PlayerInput(takedown: true))
        XCTAssertEqual(simulation.state.takedownCount, 1)
        for tick in 0..<30 { simulation.tick(input: PlayerInput(takedown: tick % 2 == 0)) }
        XCTAssertEqual(simulation.state.takedownCount, 1)
        XCTAssertEqual(simulation.state.score, 0)
        XCTAssertEqual(simulation.state.interactionTicks, 0)
    }

    func testGuardsDiscoverVisibleBodiesOnceWithoutSeeingThroughWalls() {
        let content = StealthTests().arena(guards: true, divider: true)
        var state = SentinelState(id: "g", position: Vector2(3.5, 3.5))
        var controller = SentinelController()
        let hiddenPlayer = Vector2(8.5, 3.5)
        let hiddenBody = GuardClue(id: "other", position: Vector2(6.5, 3.5), downedAtTick: 1)
        var tuning = content.configuration; tuning.guardSpeed = 0
        _ = controller.update(state: &state, definition: content.map.sentinels[0], map: content.map, player: hiddenPlayer, protected: false, noises: [], tick: 1, tuning: tuning, downedGuards: [hiddenBody])
        XCTAssertNil(state.lastKnownPosition)
        let visibleBody = GuardClue(id: "other", position: Vector2(4.5, 3.5), downedAtTick: 1)
        _ = controller.update(state: &state, definition: content.map.sentinels[0], map: content.map, player: hiddenPlayer, protected: false, noises: [], tick: 2, tuning: tuning, downedGuards: [visibleBody])
        XCTAssertEqual(state.mode, .investigate)
        XCTAssertEqual(state.lastKnownPosition, visibleBody.position)
        state.lastKnownPosition = nil; state.mode = .patrol
        _ = controller.update(state: &state, definition: content.map.sentinels[0], map: content.map, player: hiddenPlayer, protected: false, noises: [], tick: 3, tuning: tuning, downedGuards: [visibleBody])
        XCTAssertNil(state.lastKnownPosition, "The same body cannot reset search forever.")
    }

    func testEchoReplaysRealMovementExpiresAndCannotSpamOrCollect() throws {
        let content = arena()
        var simulation = GameSimulation(content: content, operative: .echo)
        for _ in 0..<60 { simulation.tick(input: PlayerInput(direction: Vector2(1, 0), sneak: true)) }
        let player = simulation.state.player
        simulation.tick(input: PlayerInput(ability: true))
        let decoy = try XCTUnwrap(simulation.state.decoy)
        XCTAssertEqual(decoy.trace.count, 60)
        XCTAssertLessThan(decoy.position.x, player.x - 2)
        XCTAssertTrue(decoy.trace.allSatisfy { Collision.canOccupy($0, radius: 0.22, map: content.map) })
        XCTAssertEqual(simulation.state.abilityCooldownTicks, 540)
        XCTAssertTrue(simulation.state.events.contains(.decoyDeployed))
        for _ in 0..<119 { simulation.tick(input: PlayerInput(ability: true)) }
        XCTAssertNotNil(simulation.state.decoy)
        simulation.tick(input: PlayerInput(ability: true))
        XCTAssertNil(simulation.state.decoy)
        XCTAssertFalse(simulation.state.noises.contains { $0.isDecoy })
        for _ in 0..<450 { simulation.tick(input: PlayerInput(ability: true)) }
        XCTAssertNil(simulation.state.decoy, "Holding ability cannot retrigger after recharge.")
        XCTAssertEqual(simulation.state.score, 0)
        simulation.tick(input: PlayerInput())
        simulation.tick(input: PlayerInput(ability: true))
        XCTAssertNotNil(simulation.state.decoy)
        simulation.restart()
        XCTAssertEqual(simulation.operative, .echo)
        XCTAssertNil(simulation.state.decoy)
        XCTAssertEqual(simulation.state.abilityCooldownTicks, 0)
        for operative in [Operative.shade, .runner] {
            var other = GameSimulation(content: content, operative: operative)
            other.tick(input: PlayerInput(ability: true))
            XCTAssertNil(other.state.decoy)
        }
    }

    func testDecoyAttractsOnlyByPerceptionAndRealPlayerHasPriority() {
        let content = StealthTests().arena(guards: true, divider: true)
        var state = SentinelState(id: "g", position: Vector2(3.5, 3.5))
        var controller = SentinelController()
        var tuning = content.configuration; tuning.guardSpeed = 0; tuning.guardChaseSpeed = 0
        let decoy = Vector2(4.5, 3.5)
        _ = controller.update(state: &state, definition: content.map.sentinels[0], map: content.map, player: Vector2(8.5, 3.5), protected: false, noises: [], tick: 1, tuning: tuning, decoy: Vector2(6.5, 3.5))
        XCTAssertNil(state.lastKnownPosition)
        _ = controller.update(state: &state, definition: content.map.sentinels[0], map: content.map, player: Vector2(8.5, 3.5), protected: false, noises: [], tick: 2, tuning: tuning, decoy: decoy)
        XCTAssertEqual(state.mode, .investigate)
        XCTAssertEqual(state.lastKnownPosition, decoy)
        XCTAssertEqual(state.exposure, 0)
        for tick in 3...10 {
            _ = controller.update(state: &state, definition: content.map.sentinels[0], map: content.map, player: Vector2(4.2, 3.5), protected: false, noises: [], tick: tick, tuning: tuning, decoy: decoy)
        }
        XCTAssertEqual(state.mode, .chase)
        XCTAssertEqual(state.lastKnownPosition, Vector2(4.2, 3.5))
        _ = controller.update(state: &state, definition: content.map.sentinels[0], map: content.map, player: Vector2(8.5, 3.5), protected: false, noises: [], tick: 11, tuning: tuning)
        XCTAssertEqual(state.lastKnownPosition, Vector2(4.2, 3.5), "Losing the decoy/player cannot reveal a hidden player position.")
    }

    func testRunnerHasTwoSequentiallyRefillingDashChargesAndCannotCancelBurst() {
        var simulation = GameSimulation(content: arena(), operative: .runner)
        XCTAssertEqual(simulation.state.dashCharges, 2)
        var starts = 0
        for tick in 0..<15 {
            simulation.tick(input: PlayerInput(dash: tick % 2 == 0))
            starts += simulation.state.events.filter { $0 == .dashStarted }.count
        }
        XCTAssertEqual(starts, 2)
        XCTAssertEqual(simulation.state.dashCharges, 0)
        for _ in 15..<151 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.dashCharges, 1)
        XCTAssertEqual(simulation.state.dashCooldownTicks, 150)
        for _ in 0..<150 { simulation.tick(input: PlayerInput()) }
        XCTAssertEqual(simulation.state.dashCharges, 2)
        XCTAssertEqual(simulation.state.dashCooldownTicks, 0)
        simulation.restart()
        XCTAssertEqual(simulation.state.dashCharges, 2)
    }

    func testRunnerBagLimitRejectsExtraLootButAllowsBonusAndEscape() {
        var content = arena()
        content.map.exit = content.map.spawn
        content.map.relics.append(RelicDefinition(id: "extra", x: 2, y: 3, value: 25))
        var simulation = GameSimulation(content: content, operative: .runner)
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.score, 100)
        XCTAssertFalse(simulation.canCarry(content.map.relics[1]))
        for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
        XCTAssertEqual(simulation.state.score, 100)
        XCTAssertFalse(simulation.state.collected.contains("extra"))
        XCTAssertEqual(simulation.state.outcome, .escaped)
        XCTAssertEqual(simulation.state.stars, 3)
        XCTAssertEqual(simulation.lootCapacity, content.mission.bonusQuota)
        XCTAssertNil(GameSimulation(content: content, operative: .shade).lootCapacity)
    }

    func testStarUnlocksUseMissionBestsRatherThanRepeatFarming() {
        var progress = CampaignProgress()
        XCTAssertEqual(Operative.allCases.filter { $0.isUnlocked(in: progress) }, [.shade])
        var win = GameSimulation(content: arena()).state
        win.outcome = .escaped; win.score = 100; win.stars = 2
        for _ in 0..<10 { progress.record(win, missionID: "gallery_01") }
        XCTAssertEqual(progress.totalStars, 2)
        XCTAssertTrue(Operative.echo.isUnlocked(in: progress))
        XCTAssertFalse(Operative.runner.isUnlocked(in: progress))
        progress.record(win, missionID: "archive_02")
        XCTAssertEqual(progress.totalStars, 4)
        XCTAssertTrue(Operative.runner.isUnlocked(in: progress))
    }
}
