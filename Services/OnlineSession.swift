import Foundation
import SwiftUI

@MainActor
final class OnlineSession: ObservableObject, MuseumSession {
    @Published private(set) var room: OnlineRoom?
    @Published private(set) var snapshot: CooperativeSnapshot?
    @Published private(set) var content: GameContent?
    @Published private(set) var connection = "idle"
    @Published private(set) var error: String?
    @Published private(set) var activePuzzleID: String?
    @Published var input = PlayerInput()
    @Published var menuVisible = false
    @Published var name = UserDefaults.standard.string(forKey: "tinyheist.online.name.v1") ?? "Player"
    @Published var serverAddress = UserDefaults.standard.string(forKey: "tinyheist.online.server.v1") ?? (Bundle.main.object(forInfoDictionaryKey: "TinyHeistServerURL") as? String ?? "")
    private(set) var playerID = ""
    private var token: String?
    private var socket: URLSessionWebSocketTask?
    private var session: URLSession?
    private var receiver: Task<Void, Never>?
    private var sender: Task<Void, Never>?
    private var reconnect: Task<Void, Never>?
    private var sequence = 0
    private var lastEventID = 0
    private var previous: CooperativeSnapshot?
    private var receivedAt = 0.0
    private var fraction = 1.0
    private var explicitLeave = false
    private var foreground = true
    var onExit: (() -> Void)?
    var onStart: (() -> Void)?
    var onFinish: (() -> Void)?
    var onEvent: ((CooperativeEvent, Vector2) -> Void)?

    static func validServerURL(_ text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)), let host = url.host,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.scheme == "wss" || (url.scheme == "ws" && ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host)) else { return nil }
        return url
    }
    var configured: Bool { Self.validServerURL(serverAddress) != nil }
    var localPlayer: CooperativePlayerSnapshot? { snapshot?.players.first { $0.id == playerID } }
    var operative: Operative { localPlayer?.operative ?? .shade }
    var isHost: Bool { room?.hostID == playerID }
    var teamOutcome: MissionOutcome { snapshot?.world.outcome ?? .playing }
    var canControl: Bool { connection == "connected" && room?.phase == "playing" && localPlayer?.state.outcome == .playing && foreground }
    var renderEveryFrame: Bool { true }
    var hideLocalPlayer: Bool { localPlayer?.state.outcome == .captured && teamOutcome == .playing }
    var spectatingName: String? { hideLocalPlayer ? snapshot?.players.first(where: { $0.state.outcome == .playing })?.name : nil }
    var state: GameState {
        guard let snapshot, let local = localPlayer else {
            if let content { return GameSimulation(content: content).state }
            return GameState(player: .zero, sentinels: [], remainingTicks: 0)
        }
        var result = snapshot.world
        let focus = hideLocalPlayer ? snapshot.players.first(where: { $0.state.outcome == .playing }) ?? local : local
        result.player = interpolate(focus.state.player, previous?.players.first { $0.id == focus.id }?.state.player)
        result.playerFacing = local.state.playerFacing; result.strikes = local.state.strikes
        result.invulnerableTicks = local.state.invulnerableTicks; result.interactionTicks = local.state.interactionTicks
        result.interactionTarget = local.state.interactionTarget; result.movement = local.state.movement
        result.dashCharges = local.state.dashCharges; result.dashCooldownTicks = local.state.dashCooldownTicks
        result.dashTicksRemaining = local.state.dashTicksRemaining; result.takedownCooldownTicks = local.state.takedownCooldownTicks
        result.abilityCooldownTicks = local.state.abilityCooldownTicks; result.decoy = local.state.decoy
        result.world.passageCooldownTicks = local.state.world.passageCooldownTicks
        result.outcome = snapshot.world.outcome == .playing ? local.state.outcome : snapshot.world.outcome
        for index in result.sentinels.indices {
            result.sentinels[index].position = interpolate(result.sentinels[index].position, previous?.world.sentinels.first { $0.id == result.sentinels[index].id }?.position)
        }
        return result
    }
    var teammates: [MuseumTeammate] {
        snapshot?.players.filter { $0.id != playerID }.map { player in
            var state = player.state
            state.player = interpolate(state.player, previous?.players.first { $0.id == player.id }?.state.player)
            return MuseumTeammate(id: player.id, name: player.name, operative: player.operative, state: state)
        } ?? []
    }
    func frame(at time: TimeInterval) { fraction = min(1, max(0, (ProcessInfo.processInfo.systemUptime - receivedAt) * 15)) }
    private func interpolate(_ point: Vector2, _ old: Vector2?) -> Vector2 {
        guard let old, old.distance(to: point) < 4 else { return point }
        return old + (point - old) * fraction
    }
    private var ownState: GameState { localPlayer?.state ?? state }
    var nearbyRelic: RelicDefinition? {
        guard let content else { return nil }
        return content.map.relics.first { !state.collected.contains($0.id) && state.player.distance(to: $0.cell.center) <= content.configuration.interactionRange && Visibility.hasLineOfSight(from: state.player, to: $0.cell.center, map: content.map) }
    }
    func canCarry(_ relic: RelicDefinition) -> Bool { content.map { operative.lootCapacity(for: $0.mission).map { ownState.score + relic.value <= $0 } ?? true } ?? false }
    var takedownTarget: SentinelState? {
        guard let content, ownState.takedownCooldownTicks == 0, ownState.invulnerableTicks == 0, ownState.dashTicksRemaining == 0, ownState.movement != .dashing else { return nil }
        return state.sentinels.first { sentinel in
            let offset = (state.player - sentinel.position).normalized
            return sentinel.disabledTicks == 0 && sentinel.exposure == 0 && sentinel.mode != .chase && sentinel.position.distance(to: state.player) <= 0.85 && offset.x * sentinel.facing.x + offset.y * sentinel.facing.y <= -0.5 && Visibility.hasLineOfSight(from: state.player, to: sentinel.position, map: content.map)
        }
    }
    var actionLabel: String {
        guard let content else { return "INTERACT" }
        if takedownTarget != nil { return "TAKEDOWN" }
        if let relic = nearbyRelic, canCarry(relic) { return "COLLECT" }
        if let task = MissionSystems.nearbyPuzzle(state: state, content: content) { return task.id == "__repair" ? "REPAIR" : "TASK" }
        if MissionSystems.nearbyPassage(state: state, content: content) != nil { return "PASSAGE" }
        if state.player.distance(to: content.map.exit.center) <= 0.65 { return "EXTRACT" }
        return nearbyRelic != nil ? "BAG FULL" : "INTERACT"
    }
    var canInteract: Bool {
        guard canControl, let content else { return false }
        if ["TAKEDOWN", "TASK", "REPAIR", "PASSAGE", "COLLECT"].contains(actionLabel) { return true }
        return actionLabel == "EXTRACT" && MissionSystems.canExtract(state: state, content: content)
    }
    var activePuzzle: TaskDefinition? { guard let content, let activePuzzleID else { return nil }; return MissionSystems.puzzle(id: activePuzzleID, state: state, content: content) }
    var puzzleProgress: PuzzleProgress { activePuzzleID == "__repair" ? state.world.repair : state.world.puzzles[activePuzzleID ?? "", default: PuzzleProgress()] }
    func instantAction() {
        guard canControl, let content else { return }
        if actionLabel == "TAKEDOWN" { input.takedown = true }
        else if actionLabel == "PASSAGE" { input.passage = true }
        else if let task = MissionSystems.nearbyPuzzle(state: state, content: content) { input = PlayerInput(); activePuzzleID = task.id }
    }
    func puzzleChoice(_ value: Int) { guard canControl, let task = activePuzzle else { return }; input.puzzle = PuzzleCommand(id: task.id, choice: value) }
    func closePuzzle() { activePuzzleID = nil; input = PlayerInput() }
    func saveAddress() { UserDefaults.standard.set(serverAddress.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "tinyheist.online.server.v1") }

    func create(operative: Operative) { var message = OnlineMessage(type: "create"); message.name = cleanName(); message.operative = operative; connect(message) }
    func join(code: String, operative: Operative) { var message = OnlineMessage(type: "join"); message.name = cleanName(); message.operative = operative; message.roomCode = code.uppercased(); connect(message) }
    private func cleanName() -> String {
        let value = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(16))
        name = value.isEmpty ? "Player" : value; UserDefaults.standard.set(name, forKey: "tinyheist.online.name.v1"); return name
    }
    private func connect(_ first: OnlineMessage, resuming: Bool = false) {
        guard let url = Self.validServerURL(serverAddress) else { error = "Add the game's secure server address in Connection settings."; return }
        stopTransport(); explicitLeave = false; error = nil; connection = resuming ? "reconnecting" : "connecting"
        saveAddress()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = resuming ? 5 : 90
        configuration.timeoutIntervalForResource = 3600
        let session = URLSession(configuration: configuration); self.session = session
        let socket = session.webSocketTask(with: url); socket.maximumMessageSize = 65536; self.socket = socket; socket.resume()
        receiver = Task { [weak self, weak socket] in
            guard let socket else { return }
            do {
                while !Task.isCancelled {
                    let message = try await socket.receive()
                    let data: Data
                    switch message { case .string(let string): data = Data(string.utf8); case .data(let bytes): data = bytes; @unknown default: continue }
                    guard !Task.isCancelled else { return }
                    self?.receive(data)
                }
            } catch { if !Task.isCancelled { self?.lostConnection() } }
        }
        send(first)
        sender = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 33_333_333)
                guard !Task.isCancelled else { return }; self?.flushInput()
            }
        }
    }
    private func send(_ message: OnlineMessage) {
        guard let socket, let data = try? JSONEncoder().encode(message), let text = String(data: data, encoding: .utf8) else { return }
        Task { [weak self, weak socket] in
            guard let socket else { return }
            do { try await socket.send(.string(text)) }
            catch { if self?.socket === socket { self?.lostConnection() } }
        }
    }
    private func receive(_ data: Data) {
        guard let message = try? JSONDecoder().decode(OnlineMessage.self, from: data), message.v == OnlineProtocol.version else { fail("This server uses an unsupported Tiny Heist version."); return }
        switch message.type {
        case "welcome":
            guard let id = message.playerID, let secret = message.token else { fail("The room connection was not accepted."); return }
            playerID = id; token = secret; sequence = max(sequence, message.seq ?? 0)
            reconnect?.cancel(); reconnect = nil; connection = "connected"; previous = nil
            if let room = message.room { updateRoom(room) }
            if let snapshot = message.snapshot { apply(snapshot) }
        case "room": if let room = message.room { updateRoom(room) }
        case "snapshot": if let snapshot = message.snapshot { apply(snapshot) }
        case "error": error = message.message ?? "The room request could not be completed."; if room == nil { connection = "idle"; stopTransport() }
        case "ended": fail(message.message ?? "The room ended.")
        case "left": leave()
        default: break
        }
    }
    private func updateRoom(_ room: OnlineRoom) {
        guard room.members.count <= 4, room.members.contains(where: { $0.id == playerID }), (try? GameContent.load(missionID: room.mapID)) != nil else { fail("The room selected an unavailable map."); return }
        let old = self.room?.phase
        if content?.mission.id != room.mapID { content = try? GameContent.load(missionID: room.mapID) }
        self.room = room
        if room.phase == "lobby" { snapshot = nil; previous = nil; lastEventID = 0; input = PlayerInput(); activePuzzleID = nil; menuVisible = false }
        if room.phase == "playing" && old != "playing" { onStart?() }
    }
    private func apply(_ snapshot: CooperativeSnapshot) {
        guard snapshot.players.count <= 4, snapshot.world.sentinels.count <= 32, snapshot.players.allSatisfy({ $0.state.player.x.isFinite && $0.state.player.y.isFinite }), snapshot.players.contains(where: { $0.id == playerID }) else { fail("Invalid room snapshot."); return }
        if let current = self.snapshot, snapshot.world.tick < current.world.tick { return }
        previous = self.snapshot; self.snapshot = snapshot; receivedAt = ProcessInfo.processInfo.systemUptime; fraction = previous == nil ? 1 : 0
        if activePuzzleID != nil && activePuzzle == nil { closePuzzle() }
        if localPlayer?.state.outcome != .playing { closePuzzle() }
        for event in snapshot.events where event.id > lastEventID { onEvent?(event, localPlayer?.state.player ?? .zero); lastEventID = event.id }
        if snapshot.world.outcome != .playing { input = PlayerInput(); activePuzzleID = nil; onFinish?() }
    }
    private func flushInput() {
        guard canControl else { return }
        var command = menuVisible ? PlayerInput() : input; command.direction = command.direction.bounded
        sequence += 1; var message = OnlineMessage(type: "input"); message.seq = sequence; message.input = command; send(message)
        if input.dash || input.ability || input.takedown || input.passage || input.puzzle != nil {
            var next = input; next.dash = false; next.ability = false; next.takedown = false; next.passage = false; next.puzzle = nil; input = next
        }
    }
    func ready(_ value: Bool) { var message = OnlineMessage(type: "ready"); message.ready = value; send(message) }
    func chooseMap(_ id: String) { var message = OnlineMessage(type: "map"); message.mapID = id; send(message) }
    func start() { send(OnlineMessage(type: "start")) }
    func rematch() { send(OnlineMessage(type: "rematch")) }
    func background() { foreground = false; input = PlayerInput(); activePuzzleID = nil; sequence += 1; var m = OnlineMessage(type: "input"); m.seq = sequence; m.input = input; send(m) }
    func resume() { foreground = true; if room?.phase == "playing" { onStart?() } }
    func dismissError() { error = nil }
    func leave() {
        explicitLeave = true; reconnect?.cancel(); reconnect = nil
        let closingSocket = socket, closingSession = session
        socket = nil; session = nil
        Task {
            if let data = try? JSONEncoder().encode(OnlineMessage(type: "leave")), let text = String(data: data, encoding: .utf8) { try? await closingSocket?.send(.string(text)) }
            closingSocket?.cancel(with: .normalClosure, reason: nil); closingSession?.invalidateAndCancel()
        }
        stopTransport(); room = nil; snapshot = nil; previous = nil; token = nil; playerID = ""; input = PlayerInput(); activePuzzleID = nil; connection = "idle"; error = nil
        menuVisible = false
        onExit?()
    }
    private func lostConnection() {
        guard !explicitLeave, connection != "reconnecting", connection != "error" else { return }
        input = PlayerInput(); activePuzzleID = nil
        guard let token, let roomCode = room?.code else { fail("Could not reach the room server. Check the address or try again after it starts."); return }
        connection = "reconnecting"; stopTransport()
        reconnect = Task { [weak self] in
            for delay in [500_000_000, 1_000_000_000, 1_000_000_000] {
                try? await Task.sleep(nanoseconds: UInt64(delay))
                guard !Task.isCancelled, let self, self.connection != "connected" else { return }
                var message = OnlineMessage(type: "resume"); message.token = token; message.roomCode = roomCode
                self.connect(message, resuming: true)
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled, self.connection != "connected" else { return }
            }
            guard !Task.isCancelled, let self, self.connection != "connected" else { return }
            self.fail("The reconnect window expired. Return to the lobby and join a new room.")
        }
    }
    private func fail(_ reason: String) { stopTransport(); reconnect?.cancel(); reconnect = nil; connection = "error"; error = reason; input = PlayerInput(); activePuzzleID = nil; onFinish?() }
    private func stopTransport() { receiver?.cancel(); sender?.cancel(); receiver = nil; sender = nil; socket?.cancel(with: .goingAway, reason: nil); socket = nil; session?.invalidateAndCancel(); session = nil }
}
