import XCTest

final class TinyHeistUITests: XCTestCase {
    @MainActor
    func testOnlineRoomWithARealSecondWebSocketPlayer() async throws {
        continueAfterFailure = false
        executionTimeAllowance = 100
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        XCTAssertTrue(app.buttons["multiplayer"].waitForExistence(timeout: 10))
        attach(app, name: "20-character-home")
        app.buttons["multiplayer"].tap()
        app.buttons["onlineConnection"].tap()
        let address = app.textFields["onlineServerAddress"]
        XCTAssertTrue(address.waitForExistence(timeout: 4))
        address.tap()
        let count = (address.value as? String)?.count ?? 0
        address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: count) + "ws://127.0.0.1:8787/rooms")
        app.buttons["saveOnlineServer"].tap()
        XCTAssertTrue(app.buttons["createRoom"].waitForExistence(timeout: 4))
        app.buttons["createRoom"].tap()
        XCTAssertTrue(app.staticTexts["onlineRoomCode"].waitForExistence(timeout: 12))
        let code = app.staticTexts["onlineRoomCode"].label
        XCTAssertEqual(code.count, 6)
        let socket = RoomTestPeer(url: try XCTUnwrap(URL(string: "ws://127.0.0.1:8787/rooms")))
        socket.resume()
        defer { socket.cancel(with: .normalClosure, reason: nil) }
        try await botSend(socket, type: "join", fields: ["roomCode": code, "name": "Test crewmate", "operative": "runner"])
        _ = try await botWait(socket, type: "welcome")
        try await botSend(socket, type: "ready", fields: ["ready": true])
        let ready = NSPredicate(format: "enabled == true")
        let start = app.buttons["onlineStart"]
        let startReady = XCTNSPredicateExpectation(predicate: ready, object: start)
        let readiness = await XCTWaiter.fulfillment(of: [startReady], timeout: 6)
        XCTAssertEqual(readiness, .completed)
        attach(app, name: "21-online-room")
        start.tap()
        XCTAssertTrue(app.staticTexts["onlineCrewCount"].waitForExistence(timeout: 12))
        XCTAssertEqual(app.staticTexts["onlineCrewCount"].label, "2 CREW")
        let joystick = app.otherElements["joystick"]
        let original = try XCTUnwrap(joystick.value as? String)
        let base = joystick.coordinate(withNormalizedOffset: CGVector(dx: 0.5,dy: 0.5))
        base.press(forDuration: 0.01, thenDragTo: base.withOffset(CGVector(dx: 50,dy: 0)), withVelocity: .fast, thenHoldForDuration: 0.5)
        XCTAssertNotEqual(joystick.value as? String, original)
        let snapshot = try await botWait(socket, type: "snapshot")
        let world = try XCTUnwrap(snapshot["snapshot"] as? [String: Any])
        XCTAssertEqual((world["players"] as? [[String: Any]])?.count, 2)
        attach(app, name: "22-online-coop")
        app.buttons["onlineMenu"].tap(); app.buttons["leaveOnlineRoom"].tap()
        XCTAssertTrue(app.buttons["randomStart"].waitForExistence(timeout: 5))
        let ended = try await botWait(socket, type: "ended")
        XCTAssertEqual(ended["message"] as? String, "The host left the room.")
    }

    @MainActor
    func testJoinAnExistingPrivateRoomAsGuest() async throws {
        continueAfterFailure = false
        executionTimeAllowance = 100
        let host = RoomTestPeer(url: try XCTUnwrap(URL(string: "ws://127.0.0.1:8787/rooms")))
        host.resume()
        defer { host.cancel(with: .normalClosure, reason: nil) }
        try await botSend(host, type: "create", fields: ["name": "Host crewmate", "operative": "echo"])
        let welcome = try await botWait(host, type: "welcome")
        let room = try XCTUnwrap(welcome["room"] as? [String: Any])
        let code = try XCTUnwrap(room["code"] as? String)
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        XCTAssertTrue(app.buttons["multiplayer"].waitForExistence(timeout: 10))
        app.buttons["multiplayer"].tap(); app.buttons["onlineConnection"].tap()
        let address = app.textFields["onlineServerAddress"]
        XCTAssertTrue(address.waitForExistence(timeout: 4)); address.tap()
        address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (address.value as? String)?.count ?? 0) + "ws://127.0.0.1:8787/rooms")
        app.buttons["saveOnlineServer"].tap()
        let field = app.textFields["roomCodeInput"]
        XCTAssertTrue(field.waitForExistence(timeout: 4)); field.tap(); field.typeText(code)
        app.buttons["joinRoom"].tap()
        XCTAssertTrue(app.buttons["onlineReady"].waitForExistence(timeout: 12))
        XCTAssertEqual(app.staticTexts["onlineRoomCode"].label, code)
        XCTAssertFalse(app.buttons["onlineStart"].exists)
        app.buttons["onlineReady"].tap()
        var everyoneReady = false
        for _ in 0..<10 {
            let update = try await botWait(host, type: "room")
            if let room = update["room"] as? [String: Any], let members = room["members"] as? [[String: Any]], members.count == 2, members.allSatisfy({ $0["ready"] as? Bool == true }) { everyoneReady = true; break }
        }
        XCTAssertTrue(everyoneReady)
        attach(app, name: "23-online-guest-ready")
        try await botSend(host, type: "start")
        XCTAssertTrue(app.staticTexts["onlineCrewCount"].waitForExistence(timeout: 12))
        XCTAssertEqual(app.staticTexts["onlineCrewCount"].label, "2 CREW")
        app.buttons["onlineMenu"].tap(); app.buttons["leaveOnlineRoom"].tap()
        XCTAssertTrue(app.buttons["randomStart"].waitForExistence(timeout: 5))
        var guestLeft = false
        for _ in 0..<10 {
            let update = try await botWait(host, type: "room")
            if let room = update["room"] as? [String: Any], let members = room["members"] as? [[String: Any]], members.count == 1 { guestLeft = true; break }
        }
        XCTAssertTrue(guestLeft)
        try await botSend(host, type: "leave")
        _ = try await botWait(host, type: "left")
    }

    @MainActor
    private func botSend(_ peer: RoomTestPeer, type: String, fields: [String: Any] = [:]) async throws {
        var object = fields; object["v"] = 1; object["revision"] = "tinyheist-five-maps-1"; object["type"] = type
        let data = try JSONSerialization.data(withJSONObject: object)
        try await peer.socket.send(.string(try XCTUnwrap(String(data: data, encoding: .utf8))))
    }
    @MainActor
    private func botWait(_ peer: RoomTestPeer, type: String) async throws -> [String: Any] {
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if !peer.messages.isEmpty {
                let object = try XCTUnwrap(JSONSerialization.jsonObject(with: peer.messages.removeFirst()) as? [String: Any])
                if object["type"] as? String == type { return object }
            } else {
                if let error = peer.error { throw error }
                try await Task.sleep(nanoseconds: 10_000_000)
            }
        }
        throw NSError(domain: "TinyHeistUITest", code: 2)
    }

    @MainActor
    func testRandomStartAvoidsPreviousMapAndRestartKeepsItsChoice() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        XCTAssertTrue(app.buttons["randomStart"].waitForExistence(timeout: 10))
        selectShade(app)
        app.buttons["randomStart"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["randomRun"].exists)
        let first = app.staticTexts["missionName"].label
        attach(app, name: "19-random-start")
        app.buttons["pause"].tap(); app.buttons["restart"].tap()
        XCTAssertEqual(app.staticTexts["missionName"].label, first)
        app.buttons["pause"].tap(); app.buttons["home"].tap()
        app.buttons["randomStart"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(app.staticTexts["missionName"].label, first)
        XCTAssertTrue(app.staticTexts["randomRun"].exists)
    }

    @MainActor
    func testMissionPuzzlesBlackoutRepairAndSecretPassage() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        XCTAssertTrue(app.buttons["soloMissions"].waitForExistence(timeout: 10))
        selectShade(app)
        app.buttons["soloMissions"].tap()
        XCTAssertTrue(app.scrollViews["mapList"].waitForExistence(timeout: 4))
        let start = app.buttons["startMission-clockwork_03"]
        for _ in 0..<6 {
            if start.exists && start.isHittable { break }
            let list = app.scrollViews["mapList"]
            list.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.85)).press(forDuration: 0.02, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.2)))
        }
        XCTAssertTrue(start.isHittable)
        attach(app, name: "13-five-map-picker")
        start.tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["missionName"].label, "CLOCKWORK GALLERY")
        app.buttons["sneak"].tap()
        try move(app, axis: 0, to: 4.5)
        app.otherElements["interact"].tap()
        XCTAssertTrue(app.staticTexts["puzzleTitle"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["puzzleTitle"].label, "Align the sigils")
        attach(app, name: "14-symbol-task")
        for value in [1, 2, 0, 3] { app.buttons["puzzleChoice-\(value)"].tap() }
        XCTAssertTrue(app.staticTexts["taskCounter"].label.contains("1/3"))
        XCTAssertTrue(app.staticTexts["sabotageStatus"].waitForExistence(timeout: 8))
        attach(app, name: "15-blackout")
        // Opening a puzzle clears held movement, so toggle Sneak again before navigating.
        if app.buttons["sneak"].value as? String != "On" { app.buttons["sneak"].tap() }
        try move(app, axis: 0, to: 6.5)
        app.otherElements["interact"].tap()
        XCTAssertTrue(app.staticTexts["puzzleTitle"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["puzzleTitle"].label, "Restore the lights")
        attach(app, name: "16-repair-switches")
        for value in [0, 2, 3] { app.buttons["puzzleChoice-\(value)"].tap() }
        XCTAssertFalse(app.staticTexts["sabotageStatus"].exists)
        if app.buttons["sneak"].value as? String != "On" { app.buttons["sneak"].tap() }
        try move(app, axis: 0, to: 4.5)
        try move(app, axis: 1, to: 10.5)
        try move(app, axis: 0, to: 12.5)
        app.otherElements["interact"].tap()
        XCTAssertTrue(app.staticTexts["puzzleTitle"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["puzzleTitle"].label, "Power the regulator")
        for value in [0, 2] { app.buttons["puzzleChoice-\(value)"].tap() }
        XCTAssertTrue(app.staticTexts["taskCounter"].label.contains("2/3"))
        if app.buttons["sneak"].value as? String != "On" { app.buttons["sneak"].tap() }
        try move(app, axis: 0, to: 3.5)
        try move(app, axis: 1, to: 11.5)
        app.otherElements["interact"].tap()
        let value = try XCTUnwrap(app.otherElements["joystick"].value as? String)
        let coordinates = value.split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(coordinates.count, 2)
        XCTAssertEqual(coordinates[0], 20.5, accuracy: 0.15)
        XCTAssertEqual(coordinates[1], 15.5, accuracy: 0.15)
        attach(app, name: "17-secret-passage")
        try move(app, axis: 0, to: 21.5)
        try move(app, axis: 1, to: 16.5)
        app.otherElements["interact"].tap()
        XCTAssertTrue(app.staticTexts["puzzleTitle"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["puzzleTitle"].label, "Tune the pendulum")
        attach(app, name: "18-dial-task")
        for _ in 0..<3 { app.buttons["puzzleChoice-1"].tap() }
        app.buttons["puzzleChoice-2"].tap()
        XCTAssertTrue(app.staticTexts["taskCounter"].label.contains("3/3"))
        XCTAssertEqual(app.staticTexts["lootScore"].label, "0 / 750")
    }

    @MainActor
    func testTouchControlsEscapeNextMissionAndSavedUnlock() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        XCTAssertTrue(app.buttons["soloMissions"].waitForExistence(timeout: 10))
        selectShade(app)
        app.buttons["soloMissions"].tap()
        app.buttons["startMission"].tap()
        XCTAssertTrue(app.otherElements["joystick"].waitForExistence(timeout: 5))

        // Quiet movement is a real player control, not injected simulation state.
        app.buttons["sneak"].tap()
        XCTAssertEqual(app.buttons["sneak"].value as? String, "On")
        try move(app, axis: 0, to: 4.5)
        try move(app, axis: 1, to: 2.5)
        let interact = app.otherElements["interact"]
        interact.press(forDuration: 0.65)
        XCTAssertEqual(app.staticTexts["lootScore"].label, "100 / 750")
        attach(app, name: "05-relic-collected")
        try move(app, axis: 0, to: 3.5)
        try move(app, axis: 1, to: 6.5)
        try move(app, axis: 0, to: 4.5)
        try move(app, axis: 1, to: 9.5)
        try move(app, axis: 0, to: 12.5)
        try move(app, axis: 1, to: 7.5)
        interact.press(forDuration: 0.65)
        XCTAssertEqual(app.staticTexts["lootScore"].label, "600 / 750")
        try move(app, axis: 1, to: 11.5)
        try move(app, axis: 0, to: 6.5)
        try move(app, axis: 1, to: 13.5)
        interact.press(forDuration: 0.65)
        XCTAssertEqual(app.staticTexts["lootScore"].label, "850 / 750")
        try move(app, axis: 1, to: 11.5)
        try move(app, axis: 0, to: 14.5)
        try move(app, axis: 1, to: 12.5)
        try move(app, axis: 0, to: 16.5)
        try move(app, axis: 1, to: 13.5)
        try move(app, axis: 0, to: 22.5)
        try move(app, axis: 1, to: 15.5)
        interact.press(forDuration: 0.65)
        XCTAssertTrue(app.staticTexts["resultTitle"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["resultTitle"].label, "Mission complete")
        attach(app, name: "06-mission-complete")
        XCTAssertTrue(app.buttons["nextMission"].exists)
        app.buttons["nextMission"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["missionName"].label, "NEON ARCHIVE")
        XCTAssertEqual(app.staticTexts["lootScore"].label, "0 / \(1_000.formatted())")
        attach(app, name: "07-neon-archive")
        app.buttons["pause"].tap()
        app.buttons["restart"].tap()
        XCTAssertEqual(app.staticTexts["missionName"].label, "NEON ARCHIVE")
        XCTAssertEqual(app.staticTexts["lootScore"].label, "0 / \(1_000.formatted())")
        app.terminate()
        app.launch()
        app.buttons["characters"].tap()
        XCTAssertTrue(app.buttons["select_echo"].isEnabled, "A real two-star mission unlocks Echo.")
        app.buttons["select_echo"].tap()
        attach(app, name: "09-echo-unlocked")
        app.buttons["back"].tap()
        app.terminate()
        app.launch()
        app.buttons["soloMissions"].tap()
        XCTAssertTrue(app.buttons["startMission-archive_02"].isEnabled)
        app.buttons["startMission-archive_02"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["missionName"].label, "NEON ARCHIVE")
        XCTAssertEqual(app.staticTexts["operativeName"].label, "ECHO")
        try move(app, axis: 0, to: 4.5)
        app.buttons["operativeAbility"].tap()
        XCTAssertFalse(app.buttons["operativeAbility"].isEnabled)
        XCTAssertTrue(app.staticTexts["operativeName"].label.contains("HOLOGRAM ACTIVE"))
        attach(app, name: "10-echo-hologram")
    }

    @MainActor
    private func move(_ app: XCUIApplication, axis: Int, to goal: Double) throws {
        let joystick = app.otherElements["joystick"]
        for _ in 0..<10 {
            let value = try XCTUnwrap(joystick.value as? String)
            let coordinates = value.split(separator: ",").compactMap { Double($0) }
            XCTAssertEqual(coordinates.count, 2)
            let delta = goal - coordinates[axis]
            if abs(delta) < 0.15 { return }
            let sign = delta > 0 ? 1.0 : -1.0
            let base = joystick.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let tip = base.withOffset(CGVector(dx: axis == 0 ? sign * 50 : 0, dy: axis == 1 ? sign * 50 : 0))
            let speed = (app.buttons["sneak"].value as? String) == "On" ? 1.5 : 3.0
            base.press(forDuration: 0.01, thenDragTo: tip, withVelocity: .fast, thenHoldForDuration: min(0.7, max(0.035, abs(delta) / speed - 0.035)))
        }
        XCTFail("Joystick did not reach target \(goal); current \(String(describing: joystick.value))")
    }

    @MainActor
    func testHomeMissionPauseRestartAndSettings() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        XCTAssertTrue(app.buttons["soloMissions"].waitForExistence(timeout: 10))
        selectShade(app)
        attach(app, name: "01-home")
        app.buttons["settings"].tap()
        XCTAssertTrue(app.sliders["effectsVolume"].waitForExistence(timeout: 3))
        app.sliders["effectsVolume"].adjust(toNormalizedSliderPosition: 0.35)
        attach(app, name: "08-audio-settings")
        XCTAssertTrue(app.switches["reducedMotionToggle"].waitForExistence(timeout: 3))
        if !app.switches["reducedMotionToggle"].isHittable { app.swipeUp() }
        app.switches["reducedMotionToggle"].tap()
        app.buttons["back"].tap()
        app.buttons["soloMissions"].tap()
        XCTAssertTrue(app.buttons["startMission"].waitForExistence(timeout: 3))
        attach(app, name: "02-missions")
        app.buttons["startMission"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.otherElements["joystick"].exists)
        XCTAssertTrue(app.buttons["sneak"].isHittable)
        XCTAssertTrue(app.buttons["dash"].isHittable)
        app.buttons["sneak"].tap()
        XCTAssertEqual(app.buttons["sneak"].value as? String, "On")
        app.buttons["dash"].tap()
        XCTAssertFalse(app.buttons["dash"].isEnabled)
        attach(app, name: "03-gameplay")
        let timer = app.staticTexts["missionTimer"]
        let initialTime = timer.label
        let changed = NSPredicate(format: "label != %@", initialTime)
        expectation(for: changed, evaluatedWith: timer)
        waitForExpectations(timeout: 5)
        app.buttons["pause"].tap()
        XCTAssertTrue(app.buttons["resume"].exists)
        attach(app, name: "04-paused")
        let pausedTime = timer.label
        let advancesWhilePaused = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in timer.label != pausedTime }, object: nil)
        advancesWhilePaused.isInverted = true
        XCTAssertEqual(XCTWaiter.wait(for: [advancesWhilePaused], timeout: 1.5), .completed)
        app.buttons["restart"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["lootScore"].label, "0 / 750")
        XCTAssertTrue(app.buttons["dash"].isEnabled)
        XCTAssertEqual(app.buttons["sneak"].value as? String, "Off")
        app.buttons["pause"].tap()
        app.buttons["home"].tap()
        XCTAssertTrue(app.buttons["soloMissions"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testCharacterSelectionAndShadeMission() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        XCTAssertTrue(app.buttons["characters"].waitForExistence(timeout: 10))
        app.buttons["characters"].tap()
        for id in ["shade", "echo", "runner"] { XCTAssertTrue(app.buttons["select_\(id)"].exists) }
        if app.buttons["select_shade"].isEnabled { app.buttons["select_shade"].tap() }
        XCTAssertTrue(app.buttons["select_shade"].label.contains("selected"))
        attach(app, name: "11-crew-selection")
        app.buttons["back"].tap()
        app.buttons["soloMissions"].tap()
        app.buttons["startMission"].tap()
        XCTAssertTrue(app.staticTexts["operativeName"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["operativeName"].label, "SHADE")
        XCTAssertTrue(app.buttons["dash"].isHittable)
        XCTAssertTrue(app.otherElements["interact"].isHittable)
        XCTAssertFalse(app.buttons["operativeAbility"].exists)
        attach(app, name: "12-shade-controls")
    }

    @MainActor
    private func selectShade(_ app: XCUIApplication) {
        app.buttons["characters"].tap()
        XCTAssertTrue(app.buttons["select_shade"].waitForExistence(timeout: 4))
        if app.buttons["select_shade"].isEnabled { app.buttons["select_shade"].tap() }
        app.buttons["back"].tap()
    }

    @MainActor
    private func attach(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }
}

/// A genuine WebSocket peer must keep receiving even while XCTest operates the app UI.
/// URLSession processes heartbeat/control frames through an outstanding receive.
@MainActor
private final class RoomTestPeer {
    let socket: URLSessionWebSocketTask
    var messages: [Data] = []
    var error: Error?
    private var receiver: Task<Void, Never>?
    init(url: URL) { socket = URLSession.shared.webSocketTask(with: url) }
    func resume() {
        socket.resume()
        receiver = Task { [weak self] in
            guard let self else { return }
            do {
                while !Task.isCancelled {
                    let message = try await socket.receive()
                    guard !Task.isCancelled else { return }
                    switch message {
                    case .string(let value): messages.append(Data(value.utf8))
                    case .data(let data): messages.append(data)
                    @unknown default: continue
                    }
                    if messages.count > 2048 { messages.removeFirst() }
                }
            } catch { if !Task.isCancelled { self.error = error } }
        }
    }
    func cancel(with code: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        receiver?.cancel(); receiver = nil; socket.cancel(with: code, reason: reason)
    }
}
