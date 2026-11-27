import SwiftUI
import AVFoundation

@MainActor
struct RootView: View {
    enum Screen { case home, missions, game, results, settings, characters, online }
    @State private var screen: Screen = .home
    @State private var crewReturn: Screen = .home
    @State private var campaign: Campaign?
    @State private var loadError: String?
    @State private var session: GameSession?
    @State private var lastMapID: String?
    @State private var mapRandom = SeededRandom(seed: UInt64.random(in: UInt64.min...UInt64.max))
    @StateObject private var preferences = Preferences()
    @StateObject private var audio = GameAudio()
    @StateObject private var online = OnlineSession()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            HeistTheme.background.ignoresSafeArea()
            if let campaign, !campaign.levels.isEmpty {
                switch screen {
                case .home:
                    HomeView(operative: preferences.selectedOperative, solo: { screen = .missions }, random: startRandom, multiplayer: { screen = .online }, settings: { screen = .settings }, characters: { crewReturn = .home; screen = .characters })
                case .missions:
                    MissionView(campaign: campaign, progress: preferences.progress, operative: preferences.selectedOperative, characters: { crewReturn = .missions; screen = .characters }, random: startRandom, start: start, back: { screen = .home })
                case .game:
                    if let session {
                        GameplayView(session: session, preferences: preferences, home: goHome)
                            .id(ObjectIdentifier(session))
                    }
                case .results:
                    if let session { results(session, campaign: campaign) }
                case .settings:
                    SettingsView(preferences: preferences, audio: audio, back: { screen = .home })
                case .characters:
                    CharacterSelectionView(preferences: preferences, back: { screen = crewReturn })
                case .online:
                    OnlineLobbyView(session: online, preferences: preferences, campaign: campaign)
                }
            } else if let loadError {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(HeistTheme.gold)
                    Text("Campaign could not be loaded").font(.headline)
                    Text(loadError).font(.callout).foregroundStyle(HeistTheme.muted)
                    Button("Try again", action: load).buttonStyle(HeistButtonStyle(primary: true))
                }.padding(32)
            } else { ProgressView("Opening the museum…") }
        }
        .foregroundStyle(.white)
        .task {
            if campaign == nil { load() }
            online.onExit = { audio.stop(); screen = .home }
            online.onStart = { updateVolumes(); audio.start() }
            online.onFinish = { audio.endAmbience() }
            online.onEvent = { event, listener in
                preferences.feedback(event.event)
                if case .playerStep = event.event, event.playerID != online.playerID { return }
                audio.handle(event.event, listener: listener)
            }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase != .active { if screen == .game { session?.pause() }; if screen == .online { online.background() }; audio.pause() }
            else if screen == .online { online.resume() }
        }
        .onChange(of: preferences.effectsVolume) { _, _ in updateVolumes() }
        .onChange(of: preferences.ambienceVolume) { _, _ in updateVolumes() }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
            if notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
                session?.pause(); if screen == .online { online.closePuzzle() }; audio.pause()
            }
        }
    }

    private func load() {
        do { campaign = try Campaign.load(); loadError = nil }
        catch { loadError = error.localizedDescription }
    }
    private func start(_ level: CampaignLevel) {
        launch(level, randomRun: false)
    }
    private func startRandom() {
        guard let campaign, let level = campaign.randomLevel(using: &mapRandom, avoiding: lastMapID) else { return }
        launch(level, randomRun: true)
    }
    private func launch(_ level: CampaignLevel, randomRun: Bool) {
        guard let campaign, preferences.progress.isUnlocked(level.id, in: campaign) else { return }
        let content = level.content
        audio.stop(); updateVolumes(); audio.start()
        let newSession = GameSession(content: content, operative: preferences.selectedOperative, randomRun: randomRun)
        lastMapID = level.id
        newSession.onEvent = { [weak newSession] event in
            preferences.feedback(event)
            if let state = newSession?.state { audio.handle(event, listener: state.player) }
        }
        newSession.onPauseChange = { paused in if paused { audio.pause() } else { updateVolumes(); audio.start() } }
        newSession.onFinish = { [weak newSession] in
            audio.endAmbience()
            if let state = newSession?.state { preferences.record(state, missionID: content.mission.id) }
            screen = .results
        }
        session = newSession
        screen = .game
    }
    private func results(_ session: GameSession, campaign: Campaign) -> some View {
        let current = campaign.levels.first { $0.id == session.content.mission.id }
        let next = session.state.outcome == .escaped && !session.randomRun ? campaign.next(after: session.content.mission.id) : nil
        return ResultView(session: session, retry: { if let current { launch(current, randomRun: session.randomRun) } },
                          next: next.map { level in { start(level) } }, nextTitle: next?.content.map.name, random: startRandom, home: goHome)
    }
    private func updateVolumes() { audio.volumes(effects: preferences.effectsVolume, ambient: preferences.ambienceVolume) }
    private func goHome() { session?.pause(); audio.stop(); session = nil; screen = .home }
}

struct MissionView: View {
    let campaign: Campaign
    let progress: CampaignProgress
    let operative: Operative
    var characters: () -> Void
    var random: () -> Void
    var start: (CampaignLevel) -> Void
    var back: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: "THE NIGHT SHIFT")
                    Text("Choose your map").font(.system(size: 25, weight: .bold, design: .rounded))
                }
                Spacer()
                Button(action: random) { Label("Random", systemImage: "shuffle") }.buttonStyle(HeistButtonStyle(primary: true)).accessibilityIdentifier("randomMission")
                Button(action: characters) { Label(operative.name, systemImage: "person.crop.square") }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("characters")
                Button(action: back) { Label("Back", systemImage: "chevron.left") }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("back")
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], alignment: .leading, spacing: 16) {
                    ForEach(campaign.levels) { level in
                        missionCard(level)
                    }
                }.contentShape(Rectangle())
            }.scrollIndicators(.hidden).accessibilityIdentifier("mapList")
        }.padding(24)
    }

    private func missionCard(_ level: CampaignLevel) -> some View {
        let index = campaign.levels.firstIndex { $0.id == level.id } ?? 0
        let unlocked = progress.isUnlocked(level.id, in: campaign)
        let record = progress.records[level.id]
        return Panel {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(String(format: "%02d", index + 1)).font(.system(size: 26, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.gold)
                    Spacer()
                    if let record { Text(String(repeating: "★", count: record.stars)).foregroundStyle(HeistTheme.gold) }
                    else if !unlocked { Image(systemName: "lock.fill").foregroundStyle(HeistTheme.muted) }
                }
                Text(level.content.map.name).font(.system(size: 22, weight: .bold, design: .rounded))
                Text(level.subtitle).font(.system(size: 12)).foregroundStyle(HeistTheme.muted)
                Text("\(level.content.map.width) × \(level.content.map.height) tiles · \(level.content.map.sentinels.count) sentinels")
                    .font(.system(size: 10, design: .monospaced)).foregroundStyle(HeistTheme.teal)
                Text("\(level.content.mission.timeLimitSeconds) seconds · \(level.content.mission.lootQuota) relic points")
                    .font(.system(size: 12)).foregroundStyle(HeistTheme.muted)
                Button { start(level) } label: {
                    HStack { Text("Start mission"); Spacer(); Image(systemName: "arrow.right") }
                }.buttonStyle(HeistButtonStyle(primary: unlocked)).disabled(!unlocked)
                    .accessibilityIdentifier(index == 0 ? "startMission" : "startMission-\(level.id)")
                if let record { Text("PERSONAL BEST  \(record.score)").font(.system(size: 9, design: .monospaced)).foregroundStyle(HeistTheme.gold) }
                if let mechanics = level.content.map.mechanics {
                    Text("\(mechanics.tasks.count) \(mechanics.tasksRequired ? "required" : "optional") tasks · \(mechanics.passages.count) passage\(mechanics.sabotages.isEmpty ? "" : " · sabotage")")
                        .font(.system(size: 10, design: .monospaced)).foregroundStyle(HeistTheme.teal)
                }
            }
        }.frame(maxWidth: .infinity).opacity(unlocked ? 1 : 0.65)
    }
}
