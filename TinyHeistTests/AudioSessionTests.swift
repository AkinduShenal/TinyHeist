#if !SWIFT_PACKAGE
import XCTest
import AVFoundation
@testable import TinyHeist

final class AudioSessionTests: XCTestCase {
    @MainActor
    func testFullBagDoesNotHideANearbyTaskOrAnEligibleExit() async throws {
        var content = StealthTests().arena()
        content.map.exit = content.map.spawn
        content.map.relics.append(RelicDefinition(id: "extra", x: 3, y: 3, value: 25))
        content.map.mechanics = MissionMechanics(tasks: [TaskDefinition(id: "side", title: "Side task", kind: .sequence, cell: Cell(x: 3, y: 4), solution: [0, 1])], tasksRequired: false, passages: [], sabotages: [])
        let session = GameSession(content: content, operative: .runner)
        var time = 0.0; session.frame(at: time)
        session.input.interact = true
        for _ in 0..<12 { time += GameSimulation.step; session.frame(at: time) }
        XCTAssertEqual(session.state.score, 100)
        session.input = PlayerInput(direction: Vector2(1, 0), sneak: true)
        for _ in 0..<8 { time += GameSimulation.step; session.frame(at: time) }
        session.input = PlayerInput()
        XCTAssertEqual(session.actionLabel, "EXTRACT")
        XCTAssertTrue(session.canInteract)
        session.input = PlayerInput(direction: Vector2(1, 0), sneak: true)
        for _ in 0..<6 { time += GameSimulation.step; session.frame(at: time) }
        session.input = PlayerInput(direction: Vector2(0, 1), sneak: true)
        for _ in 0..<8 { time += GameSimulation.step; session.frame(at: time) }
        session.input = PlayerInput()
        XCTAssertNotNil(session.simulation.nearbyRelic)
        XCTAssertEqual(session.actionLabel, "TASK")
        session.instantAction()
        XCTAssertEqual(session.activePuzzleID, "side")
    }

    @MainActor
    func testLiveTaskCommandsPauseAndRestartKeepWorldStateAuthoritative() async throws {
        let session = GameSession(content: try GameContent.load(missionID: "clockwork_03"))
        var time = 0.0
        session.frame(at: time)
        session.input = PlayerInput(direction: Vector2(1, 0), sneak: true)
        for _ in 0..<40 { time += GameSimulation.step; session.frame(at: time) }
        session.instantAction()
        XCTAssertEqual(session.activePuzzle?.kind, .sequence)
        let openTick = session.state.tick
        for _ in 0..<145 { time += GameSimulation.step; session.frame(at: time) }
        XCTAssertGreaterThan(session.state.tick, openTick)
        XCTAssertEqual(session.sabotageKind, .blackout)
        for value in [2, 0, 3] { session.puzzleChoice(value); time += GameSimulation.step; session.frame(at: time) }
        XCTAssertNil(session.activePuzzleID)
        XCTAssertEqual(session.state.world.completedTasks, 1)
        session.input = PlayerInput(direction: Vector2(1, 0), sneak: true)
        for _ in 0..<40 { time += GameSimulation.step; session.frame(at: time) }
        session.instantAction()
        XCTAssertEqual(session.activePuzzleID, "__repair")
        session.puzzleChoice(0)
        let remaining = session.state.world.sabotage?.remainingTicks
        session.pause(); session.frame(at: 1000)
        XCTAssertEqual(session.input, PlayerInput())
        XCTAssertNil(session.activePuzzleID)
        XCTAssertEqual(session.state.world.sabotage?.remainingTicks, remaining)
        session.resume(); session.frame(at: 2000); session.frame(at: 2000 + GameSimulation.step)
        XCTAssertEqual(session.state.world.sabotage?.remainingTicks, (remaining ?? 0) - 1)
        session.restart()
        XCTAssertEqual(session.state.world.completedTasks, 0)
        XCTAssertNil(session.state.world.sabotage)
        XCTAssertNil(session.activePuzzleID)
    }

    @MainActor
    func testGuardsCanCaptureDuringALivePuzzleAndCloseItsPanel() async throws {
        var content = StealthTests().arena(guards: true)
        content.map.relics[0].x = 8; content.map.relics[0].y = 8
        content.map.sentinels[0].patrol = [Cell(x: 4, y: 3), Cell(x: 2, y: 3)]
        content.map.mechanics = MissionMechanics(tasks: [TaskDefinition(id: "live", title: "Live task", kind: .sequence, cell: Cell(x: 3, y: 3), solution: [0, 1])], tasksRequired: true, passages: [], sabotages: [])
        let session = GameSession(content: content)
        session.frame(at: 0); session.input = PlayerInput(direction: Vector2(1, 0), sneak: true)
        for tick in 1...5 { session.frame(at: Double(tick) * GameSimulation.step) }
        session.instantAction()
        XCTAssertEqual(session.activePuzzleID, "live")
        for tick in 6...100 { session.frame(at: Double(tick) * GameSimulation.step) }
        XCTAssertGreaterThanOrEqual(session.state.strikes, 1)
        XCTAssertNil(session.activePuzzleID)
        XCTAssertEqual(session.state.world.completedTasks, 0)
    }

    @MainActor
    func testOriginalAudioResourcesDecodeAndPlaybackStopsWhenPaused() async throws {
        let audio = GameAudio()
        XCTAssertEqual(audio.loadedEffectCount, SoundCue.allCases.count)
        XCTAssertTrue(audio.hasAmbience)
        for cue in SoundCue.allCases {
            let url = try XCTUnwrap(Bundle.main.url(forResource: cue.rawValue, withExtension: "wav", subdirectory: "GameData/audio"))
            let file = try AVAudioFile(forReading: url)
            XCTAssertEqual(file.fileFormat.channelCount, 1)
            XCTAssertGreaterThan(file.length, 1000)
            XCTAssertEqual(file.fileFormat.sampleRate, 22050)
        }
        audio.volumes(effects: 0.4, ambient: 0.2)
        audio.start()
        XCTAssertTrue(audio.isAmbiencePlaying)
        audio.play(.loot)
        audio.pause()
        XCTAssertFalse(audio.isAmbiencePlaying)
        audio.start()
        XCTAssertTrue(audio.isAmbiencePlaying)
        audio.volumes(effects: 0, ambient: 0)
        XCTAssertFalse(audio.isAmbiencePlaying)
        audio.volumes(effects: 0.4, ambient: 0.2)
        XCTAssertTrue(audio.isAmbiencePlaying)
        audio.stop()
        XCTAssertFalse(audio.isAmbiencePlaying)
    }

    @MainActor
    func testPauseClearsControlsFreezesDashAndResumeDoesNotCatchUpWallTime() async throws {
        let session = GameSession(content: try GameContent.load())
        session.frame(at: 0)
        session.input = PlayerInput(direction: Vector2(1, 0), sneak: true, dash: true)
        session.frame(at: GameSimulation.step)
        XCTAssertGreaterThan(session.state.dashCooldownTicks, 0)
        let tick = session.state.tick
        let cooldown = session.state.dashCooldownTicks
        session.input.takedown = true
        session.pause()
        session.frame(at: 100)
        XCTAssertEqual(session.state.tick, tick)
        XCTAssertEqual(session.state.dashCooldownTicks, cooldown)
        XCTAssertEqual(session.input, PlayerInput())
        session.resume()
        session.frame(at: 200)
        XCTAssertEqual(session.state.tick, tick)
        session.frame(at: 200 + GameSimulation.step)
        XCTAssertEqual(session.state.tick, tick + 1)
        session.restart()
        XCTAssertEqual(session.state.tick, 0)
        XCTAssertEqual(session.state.dashCooldownTicks, 0)
        XCTAssertFalse(session.input.sneak)
    }

    @MainActor
    func testQuickTakedownPressIsQueuedUntilOneFixedTickAndConsumedOnce() async throws {
        let session = GameSession(content: StealthTests().arena(guards: true))
        session.frame(at: 0)
        session.input.direction = Vector2(1, 0); session.input.sneak = true
        for tick in 1...5 { session.frame(at: Double(tick) * GameSimulation.step) }
        session.input.direction = .zero
        XCTAssertEqual(session.actionLabel, "TAKEDOWN")
        session.input.takedown = true
        session.frame(at: 5 * GameSimulation.step + 0.01)
        XCTAssertTrue(session.input.takedown, "A quick press survives a render frame with no simulation tick.")
        session.frame(at: 6 * GameSimulation.step)
        XCTAssertEqual(session.state.takedownCount, 1)
        XCTAssertEqual(session.state.sentinels[0].disabledTicks, 450)
        XCTAssertFalse(session.input.takedown)
        XCTAssertEqual(session.state.score, 0)
        session.frame(at: 7 * GameSimulation.step)
        XCTAssertEqual(session.state.takedownCount, 1)
        XCTAssertEqual(session.state.sentinels[0].disabledTicks, 449)
    }
}
#endif
