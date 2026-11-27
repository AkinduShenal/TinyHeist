import SwiftUI
import SpriteKit

@MainActor
struct GameplayView: View {
    @ObservedObject var session: GameSession
    @ObservedObject var preferences: Preferences
    var home: () -> Void
    @State private var scene: MuseumScene
    @Environment(\.accessibilityReduceMotion) private var systemReducedMotion

    init(session: GameSession, preferences: Preferences, home: @escaping () -> Void) {
        self.session = session; self.preferences = preferences; self.home = home
        let scene = MuseumScene(content: session.content, operative: session.operative)
        scene.session = session
        _scene = State(initialValue: scene)
    }

    private var time: String { String(format: "%02d:%02d", session.state.remainingSeconds / 60, session.state.remainingSeconds % 60) }
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                SpriteView(scene: scene, preferredFramesPerSecond: 60)
                    .ignoresSafeArea().accessibilityHidden(true)
                LinearGradient(colors: [.black.opacity(0.85), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 110).frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea().allowsHitTesting(false)
                LinearGradient(colors: [.clear, .black.opacity(0.72)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 150).frame(maxHeight: .infinity, alignment: .bottom).ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing: 0) {
                    hud
                    Spacer()
                    HStack(alignment: .bottom) {
                        VStack(spacing: 10) {
                            JoystickView { session.input.direction = $0 }
                                .accessibilityValue(String(format: "%.2f,%.2f", session.state.player.x, session.state.player.y))
                            Text("MOVE").font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(2).foregroundStyle(HeistTheme.muted)
                        }.frame(width: 130)
                        Spacer()
                        VStack(spacing: 12) {
                            Text(session.state.takedownCooldownTicks > 0 ? "TAKEDOWN · \((session.state.takedownCooldownTicks + 29) / 30)s" : "TAKEDOWN READY")
                                .font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(1).foregroundStyle(HeistTheme.muted)
                            HStack(spacing: 8) {
                                HoldActionView(title: session.actionLabel, enabled: session.canInteract, progress: session.interactionProgress, onInstantAction: { session.instantAction() }) { session.input.interact = $0 }
                                OperativeAbilityView(operative: session.operative, cooldownTicks: session.state.abilityCooldownTicks, active: session.state.decoy != nil, capacity: session.simulation.lootCapacity) { session.input.ability = true }
                            }
                            StealthControls(sneak: $session.input.sneak, cooldownTicks: session.state.dashCooldownTicks, charges: session.state.dashCharges, maxCharges: session.operative.maxDashCharges, active: session.state.dashTicksRemaining > 0) { session.input.dash = true }

                        }.frame(width: 168)
                    }.padding(.bottom, 25)
                    Text(session.context)
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(session.notice == nil ? HeistTheme.muted : HeistTheme.gold)
                        .multilineTextAlignment(.center).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 32)
                        .background(.black.opacity(0.5), in: Capsule())
                        .accessibilityIdentifier("objectiveHint")
                }.padding(.horizontal, 14)
                MissionMinimap(content: session.content, state: session.state)
                    .frame(width: geometry.size.width < 700 ? 108 : 126, height: 68)
                    .padding(.top, 69).padding(.trailing, 15)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                if let task = session.activePuzzle { PuzzleView(session: session, task: task) }
                if session.isPaused { pauseOverlay }
            }
        }
        .onAppear { scene.reducedMotion = preferences.reducedMotion || systemReducedMotion }
        .onChange(of: preferences.reducedMotion) { _, value in scene.reducedMotion = value || systemReducedMotion }
        .onChange(of: systemReducedMotion) { _, value in scene.reducedMotion = value || preferences.reducedMotion }
        .onDisappear { session.pause() }
    }

    private var hud: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text(session.content.map.name.uppercased()).accessibilityIdentifier("missionName").font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(1.5).foregroundStyle(HeistTheme.muted)
                Label("\(session.state.score) / \(session.content.mission.lootQuota)", systemImage: "diamond.fill")
                    .font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(HeistTheme.gold).monospacedDigit()
                    .accessibilityIdentifier("lootScore")
                HStack(spacing: 4) {
                    ForEach(0..<session.content.mission.maxCaptureStrikes, id: \.self) { index in
                        Image(systemName: index < session.state.strikes ? "xmark.shield.fill" : "shield.fill")
                            .foregroundStyle(index < session.state.strikes ? HeistTheme.danger : HeistTheme.teal).font(.system(size: 10))
                    }
                    Text("\(session.content.mission.maxCaptureStrikes - session.state.strikes) CHANCES").font(.system(size: 8, design: .monospaced)).foregroundStyle(HeistTheme.muted)
                    Text(session.state.movement == .dashing ? "· LOUD" : session.input.sneak ? "· QUIET" : "")
                        .font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.teal)

                }
                Text(session.operative.name.uppercased() + (session.state.decoy != nil ? " · HOLOGRAM ACTIVE" : ""))
                    .font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(session.operative.color).accessibilityIdentifier("operativeName")
                if let mechanics = session.content.map.mechanics, !mechanics.tasks.isEmpty {
                    Text("TASKS \(session.state.world.completedTasks)/\(mechanics.tasks.count) · \(mechanics.tasksRequired ? "REQUIRED" : "OPTIONAL")")
                        .font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.teal).accessibilityIdentifier("taskCounter")
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 3) {
                Text(time).font(.system(size: 23, weight: .medium, design: .monospaced)).monospacedDigit()
                    .foregroundStyle(session.state.remainingSeconds <= 20 ? HeistTheme.danger : .white).accessibilityIdentifier("missionTimer")
                Text("TIME REMAINING").font(.system(size: 7, design: .monospaced)).tracking(1.2).foregroundStyle(HeistTheme.muted)
                if let kind = session.sabotageKind, let active = session.state.world.sabotage {
                    Text("\(kind == .blackout ? "BLACKOUT" : "EXIT SEALED") · \((active.remainingTicks + 29) / 30)s")
                        .font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.gold).accessibilityIdentifier("sabotageStatus")
                }
                if session.randomRun { Text("RANDOM MAP").font(.system(size: 7, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.teal).accessibilityIdentifier("randomRun") }
            }
            HStack(spacing: 12) {
                VStack(alignment: .trailing, spacing: 6) {
                    Label(session.state.isChased ? "CHASED" : session.state.exposure > 0 ? "EXPOSED" : session.state.isSearched ? "SEARCHING" : "HIDDEN", systemImage: session.state.isChased ? "exclamationmark.triangle.fill" : session.state.isSearched ? "ear" : session.state.exposure > 0 ? "eye.fill" : "eye.slash")
                        .accessibilityIdentifier("guardStatus")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(session.state.exposure > 0 ? HeistTheme.danger : HeistTheme.teal)
                    ProgressView(value: min(1, session.state.exposure / session.content.configuration.captureExposure))
                        .tint(HeistTheme.danger).frame(width: 80)
                }
                Button { session.pause() } label: { Image(systemName: "pause.fill").frame(width: 44, height: 44).background(HeistTheme.panel, in: RoundedRectangle(cornerRadius: 12)) }
                    .accessibilityLabel("Pause mission").accessibilityIdentifier("pause")
            }.frame(maxWidth: .infinity, alignment: .trailing)
        }.padding(.top, 6)
    }

    private var pauseOverlay: some View {
        ZStack {
            HeistTheme.background.opacity(0.94).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    Eyebrow(text: "TAKE A BREATH")
                    Text("Mission paused").font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("Tap SNEAK for quiet movement. DASH is loud. Tap TAKEDOWN from behind for an instant hit.\nCyan consoles open live tasks; violet paired markers are noisy passages with a 3s recharge.\nNew maps require all tasks and loot quota. Repair the blue console during sabotage, or wait for its countdown.\n\(session.operative.name): \(session.operative.details)\nCollect \(session.content.mission.lootQuota) points, then hold EXTRACT. Two captures end the run.")
                        .font(.system(size: 13)).foregroundStyle(HeistTheme.muted).multilineTextAlignment(.center).lineSpacing(4)
                    HStack(spacing: 12) {
                        Button("Resume") { session.resume() }.buttonStyle(HeistButtonStyle(primary: true)).accessibilityIdentifier("resume")
                        Button("Restart") { session.restart() }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("restart")
                        Button("Home", action: home).buttonStyle(HeistButtonStyle()).accessibilityIdentifier("home")
                    }
                    HStack(spacing: 24) {
                        Toggle("Haptics", isOn: $preferences.haptics)
                        Toggle("Reduced motion", isOn: $preferences.reducedMotion)
                    }.toggleStyle(.switch).tint(HeistTheme.teal).font(.system(size: 12)).frame(maxWidth: 420)
                }.padding(28)
            }
        }
    }
}
