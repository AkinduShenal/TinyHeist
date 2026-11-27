import XCTest
#if SWIFT_PACKAGE
@testable import GameCore
#else
@testable import TinyHeist
#endif

final class CampaignTests: XCTestCase {
    private var dataDirectory: URL {
        #if SWIFT_PACKAGE
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("GameData")
        #else
        return Bundle.main.bundleURL.appendingPathComponent("GameData")
        #endif
    }

    func testCampaignLoadsDistinctLargerPlayableEnvironments() throws {
        let campaign = try Campaign.load(directory: dataDirectory)
        XCTAssertEqual(campaign.levels.count, 5)
        XCTAssertEqual(campaign.levels.map(\.content.map.name), ["Midnight Museum", "Neon Archive", "Clockwork Gallery", "Verdant Conservatory", "Lunar Depot"])
        for level in campaign.levels {
            try MapValidator.validate(level.content.map, mission: level.content.mission)
            XCTAssertGreaterThan(level.content.map.width * level.content.map.height, 15 * 11 * 2)
            XCTAssertFalse(level.content.map.fixtures?.isEmpty ?? true)
            XCTAssertFalse(level.content.map.rooms?.isEmpty ?? true)
        }
        XCTAssertEqual(campaign.next(after: "gallery_01")?.id, "archive_02")
        XCTAssertEqual(campaign.next(after: "archive_02")?.id, "clockwork_03")
        XCTAssertNil(campaign.next(after: "lunar_05"))
        XCTAssertNil(campaign.next(after: "missing"))
    }

    func testAllKnownMapsAreSelectableAndEarnedBestsSurviveCodableRoundTrip() throws {
        let campaign = try Campaign.load(directory: dataDirectory)
        var progress = CampaignProgress()
        XCTAssertTrue(progress.isUnlocked("gallery_01", in: campaign))
        XCTAssertTrue(progress.isUnlocked("archive_02", in: campaign))
        XCTAssertFalse(progress.isUnlocked("missing", in: campaign))
        var state = GameSimulation(content: campaign.levels[0].content).state
        state.outcome = .captured; state.score = 1500
        progress.record(state, missionID: "gallery_01")
        XCTAssertTrue(progress.records.isEmpty)
        state.outcome = .escaped; state.score = 850; state.stars = 2
        progress.record(state, missionID: "gallery_01")
        let restored = try JSONDecoder().decode(CampaignProgress.self, from: JSONEncoder().encode(progress))
        XCTAssertEqual(restored, progress)
        XCTAssertTrue(restored.isUnlocked("archive_02", in: campaign))
        state.score = 750; state.stars = 1
        progress.record(state, missionID: "gallery_01")
        XCTAssertEqual(progress.records["gallery_01"], MissionRecord(score: 850, stars: 2))
        XCTAssertNil(progress.records["archive_02"])
    }

    func testFixtureCollisionAndSceneryValidation() throws {
        var content = try Campaign.load(directory: dataDirectory).levels[0].content
        for fixture in content.map.fixtures ?? [] {
            XCTAssertFalse(Collision.canOccupy(fixture.cell.center, radius: 0.22, map: content.map))
        }
        content.map.fixtures?[0].x = content.map.spawn.x
        content.map.fixtures?[0].y = content.map.spawn.y
        XCTAssertThrowsError(try MapValidator.validate(content.map, mission: content.mission))
    }

    func testResourceIdentifiersCannotEscapeGameDataDirectory() {
        XCTAssertThrowsError(try GameContent.load(directory: dataDirectory, missionID: "../../Info"))
    }

    func testExpandedMuseumCanBeWonAndNextStartsFresh() throws {
        let campaign = try Campaign.load(directory: dataDirectory)
        for operative in Operative.allCases {
            var simulation = GameSimulation(content: campaign.levels[0].content, operative: operative)
            for goal in [Cell(x: 4, y: 2), Cell(x: 3, y: 6), Cell(x: 9, y: 6), Cell(x: 9, y: 9), Cell(x: 12, y: 7), Cell(x: 12, y: 11), Cell(x: 6, y: 13)] {
                travel(to: goal, simulation: &simulation)
                for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
            }
            XCTAssertGreaterThanOrEqual(simulation.state.score, 750)
            travel(to: simulation.content.map.exit, simulation: &simulation)
            for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
            XCTAssertEqual(simulation.state.outcome, .escaped)
            var progress = CampaignProgress()
            progress.record(simulation.state, missionID: simulation.content.mission.id)
            let next = try XCTUnwrap(campaign.next(after: simulation.content.mission.id))
            XCTAssertTrue(progress.isUnlocked(next.id, in: campaign))
            let second = GameSimulation(content: next.content)
            XCTAssertEqual(second.state.score, 0)
            XCTAssertEqual(second.state.strikes, 0)
            XCTAssertEqual(second.state.tick, 0)
            XCTAssertEqual(second.state.remainingSeconds, 180)
            XCTAssertEqual(second.content.map.name, "Neon Archive")
            XCTAssertEqual(second.state.sentinels.count, 3)
        }
    }

    func testNeonArchiveCanBeWonWithItsOwnQuotaAndGuards() throws {
        let campaign = try Campaign.load(directory: dataDirectory)
        for operative in Operative.allCases {
            var simulation = GameSimulation(content: campaign.levels[1].content, operative: operative)
            // Observe the starting patrol phase before taking the quiet route across the archive.
            for _ in 0..<195 { simulation.tick(input: PlayerInput()) }
            for goal in [Cell(x: 6, y: 5), Cell(x: 5, y: 12), Cell(x: 14, y: 11)] {
                travel(to: goal, simulation: &simulation)
                for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
            }
            XCTAssertGreaterThanOrEqual(simulation.state.score, 1000)
            for goal in [Cell(x: 14, y: 13), Cell(x: 19, y: 13), Cell(x: 26, y: 13), Cell(x: 26, y: 16), simulation.content.map.exit] {
                travel(to: goal, simulation: &simulation)
            }
            for _ in 0..<12 { simulation.tick(input: PlayerInput(interact: true)) }
            XCTAssertEqual(simulation.state.outcome, .escaped)
        }
    }


    private func travel(to goal: Cell, simulation: inout GameSimulation) {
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
        XCTAssertGreaterThan(budget, 0, "A real route must finish within the simulation budget.")
    }
}
