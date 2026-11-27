#if !SWIFT_PACKAGE
import XCTest
@testable import TinyHeist

final class PreferencesTests: XCTestCase {
    @MainActor
    func testMissionUnlockPersistsAcrossPreferenceInstancesAndKeepsLegacySettings() async throws {
        let suite = "TinyHeistTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("{\"reducedMotion\":true,\"haptics\":false,\"bestScore\":600,\"bestStars\":2}".utf8), forKey: "tinyheist.preferences.v1")
        let preferences = Preferences(defaults: defaults)
        XCTAssertTrue(preferences.reducedMotion)
        XCTAssertFalse(preferences.haptics)
        XCTAssertEqual(preferences.effectsVolume, 0.7)
        XCTAssertEqual(preferences.ambienceVolume, 0.18)
        preferences.effectsVolume = 0.35
        preferences.ambienceVolume = 0
        XCTAssertEqual(preferences.bestScore, 600)
        let campaign = try Campaign.load()
        XCTAssertEqual(preferences.progress.records["gallery_01"], MissionRecord(score: 600, stars: 2))
        XCTAssertTrue(preferences.progress.isUnlocked("archive_02", in: campaign))
        var completed = GameSimulation(content: campaign.levels[0].content).state
        completed.outcome = .escaped; completed.score = 850; completed.stars = 2
        preferences.record(completed, missionID: "gallery_01")
        let restored = Preferences(defaults: defaults)
        XCTAssertTrue(restored.progress.isUnlocked("archive_02", in: campaign))
        XCTAssertEqual(restored.progress.records["gallery_01"]?.score, 850)
        XCTAssertEqual(restored.bestScore, 850)
        XCTAssertTrue(restored.reducedMotion)
        XCTAssertFalse(restored.haptics)
        XCTAssertEqual(restored.effectsVolume, 0.35)
        XCTAssertEqual(restored.ambienceVolume, 0)
    }

    @MainActor
    func testFreshPreferencesAllowAllMapChoicesButKeepOperativesEarned() async throws {
        let suite = "TinyHeistTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        XCTAssertTrue(preferences.progress.records.isEmpty)
        XCTAssertTrue(preferences.progress.isUnlocked("archive_02", in: try Campaign.load()))
        XCTAssertEqual(preferences.selectedOperative, .shade)
        XCTAssertFalse(Operative.echo.isUnlocked(in: preferences.progress))
    }

    @MainActor
    func testCharacterSelectionRequiresEarnedStarsAndPersistsWithoutLosingSettings() async throws {
        let suite = "TinyHeistTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        XCTAssertEqual(preferences.selectedOperative, .shade)
        preferences.select(.runner)
        XCTAssertEqual(preferences.selectedOperative, .shade)
        var win = GameSimulation(content: try Campaign.load().levels[0].content).state
        win.outcome = .escaped; win.score = 850; win.stars = 2
        preferences.record(win, missionID: "gallery_01")
        preferences.select(.echo)
        preferences.effectsVolume = 0.3
        XCTAssertEqual(Preferences(defaults: defaults).selectedOperative, .echo)
        preferences.record(win, missionID: "archive_02")
        preferences.select(.runner)
        let restored = Preferences(defaults: defaults)
        XCTAssertEqual(restored.selectedOperative, .runner)
        XCTAssertEqual(restored.progress.totalStars, 4)
        XCTAssertEqual(restored.effectsVolume, 0.3)
    }

    @MainActor
    func testUnknownOrLockedSavedCharacterFallsBackWithoutErasingProgress() async throws {
        let suite = "TinyHeistTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for id in ["future_character", "runner"] {
            defaults.set(Data("{\"reducedMotion\":true,\"haptics\":false,\"bestScore\":600,\"bestStars\":2,\"selectedOperativeID\":\"\(id)\"}".utf8), forKey: "tinyheist.preferences.v1")
            let preferences = Preferences(defaults: defaults)
            XCTAssertEqual(preferences.selectedOperative, .shade)
            XCTAssertEqual(preferences.progress.totalStars, 2)
            XCTAssertEqual(preferences.bestScore, 600)
            XCTAssertTrue(preferences.reducedMotion)
            XCTAssertFalse(preferences.haptics)
        }
    }
}
#endif
