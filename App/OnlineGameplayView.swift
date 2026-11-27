import SwiftUI
import SpriteKit

@MainActor
struct OnlineGameplayView: View {
    @ObservedObject var session: OnlineSession
    @ObservedObject var preferences: Preferences
    let content: GameContent
    @State private var scene: MuseumScene
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    init(session: OnlineSession, preferences: Preferences, content: GameContent) {
        self.session = session; self.preferences = preferences; self.content = content
        let scene = MuseumScene(content: content, operative: session.operative); scene.session = session
        _scene = State(initialValue: scene)
    }
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                SpriteView(scene: scene, preferredFramesPerSecond: 60).ignoresSafeArea().accessibilityHidden(true)
                LinearGradient(colors: [.black.opacity(0.85), .clear], startPoint: .top, endPoint: .bottom).frame(height: 120).frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea().allowsHitTesting(false)
                LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom).frame(height: 160).frame(maxHeight: .infinity, alignment: .bottom).ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing: 0) {
                    hud
                    Spacer()
                    HStack(alignment: .bottom) {
                        JoystickView { session.input.direction = $0 }.accessibilityValue(String(format: "%.2f,%.2f", session.state.player.x, session.state.player.y))
                        Spacer()
                        VStack(spacing: 10) {
                            HStack(spacing: 8) {
                                HoldActionView(title: session.actionLabel, enabled: session.canInteract, progress: Double(session.localPlayer?.state.interactionTicks ?? 0) / 12, onInstantAction: { session.instantAction() }) { session.input.interact = $0 }
                                OperativeAbilityView(operative: session.operative, cooldownTicks: session.state.abilityCooldownTicks, active: session.state.decoy != nil, capacity: session.operative.lootCapacity(for: content.mission)) { session.input.ability = true }
                            }
                            StealthControls(sneak: $session.input.sneak, cooldownTicks: session.state.dashCooldownTicks, charges: session.state.dashCharges, maxCharges: session.operative.maxDashCharges, active: session.state.dashTicksRemaining > 0) { session.input.dash = true }
                        }.frame(width: 168)
                    }.disabled(!session.canControl).padding(.bottom, 20)
                    Text(session.localPlayer?.state.outcome == .captured ? "Captured · Watching \(session.spectatingName ?? "your crew")" : (content.map.mechanics?.tasksRequired == true ? "Shared loot · Finish tasks, then reach the exit" : "Shared loot · Reach the quota, then escape"))
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(HeistTheme.gold).padding(10).frame(maxWidth: .infinity)
                        .background(.black.opacity(0.65), in: Capsule())
                }.padding(.horizontal, 14)
                MissionMinimap(content: content, state: session.state).frame(width: geometry.size.width < 700 ? 108 : 126, height: 68)
                    .padding(.top, 74).padding(.trailing, 15).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                if let task = session.activePuzzle { PuzzleView(session: session, task: task) }
                if session.menuVisible { menu }
                if session.teamOutcome != .playing { result }
                if session.connection == "reconnecting" || session.connection == "error" { connectionOverlay }
            }
        }
        .onAppear { scene.reducedMotion = preferences.reducedMotion || reducedMotion }
        .onChange(of: preferences.reducedMotion) { _, value in scene.reducedMotion = value || reducedMotion }
        .onChange(of: reducedMotion) { _, value in scene.reducedMotion = value || preferences.reducedMotion }
        .onDisappear { session.input = PlayerInput() }
    }
    private var hud: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text(content.map.name.uppercased()).font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.muted)
                Label("\(session.state.score) / \(content.mission.lootQuota)", systemImage: "diamond.fill").font(.system(size: 17, weight: .bold)).foregroundStyle(HeistTheme.gold).accessibilityIdentifier("onlineLootScore")
                Text("TASKS \(session.state.world.completedTasks)/\(content.map.mechanics?.tasks.count ?? 0) · \(session.state.strikes)/2 CAPTURES").font(.system(size: 8, design: .monospaced)).foregroundStyle(HeistTheme.teal)
            }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 5) {
                Text(String(format: "%02d:%02d", session.state.remainingSeconds / 60, session.state.remainingSeconds % 60)).font(.system(size: 23, design: .monospaced)).monospacedDigit()
                if let kind = MissionSystems.activeKind(state: session.state, content: content), let active = session.state.world.sabotage {
                    Text("\(kind == .blackout ? "BLACKOUT" : "EXIT SEALED") · \((active.remainingTicks + 29) / 30)s").font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.gold)
                }
            }
            HStack(spacing: 12) {
                Label("\(session.snapshot?.players.count ?? 0) CREW", systemImage: "person.2.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(HeistTheme.teal).accessibilityIdentifier("onlineCrewCount")
                Button { session.input = PlayerInput(); session.menuVisible = true } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44).background(HeistTheme.panel, in: RoundedRectangle(cornerRadius: 12)) }
                    .accessibilityLabel("Room menu").accessibilityIdentifier("onlineMenu")
            }.frame(maxWidth: .infinity, alignment: .trailing)
        }.padding(.top, 6)
    }
    private var menu: some View {
        ZStack {
            HeistTheme.background.opacity(0.95).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("Your crew is still playing").font(.system(size: 27, weight: .bold, design: .rounded))
                Text("Online missions keep moving while this menu is open.").foregroundStyle(HeistTheme.muted)
                HStack(spacing: 12) {
                    Button("Resume") { session.menuVisible = false }.buttonStyle(HeistButtonStyle(primary: true))
                    Button("Leave room") { session.leave() }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("leaveOnlineRoom")
                }
            }.padding(24)
        }
    }
    private var result: some View {
        ZStack {
            HeistTheme.background.opacity(0.96).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: session.teamOutcome == .escaped ? "checkmark.seal.fill" : "moon.zzz").font(.system(size: 36)).foregroundStyle(HeistTheme.gold)
                Text(session.teamOutcome == .escaped ? "The crew escaped" : "Mission ended").font(.system(size: 30, weight: .bold, design: .rounded)).accessibilityIdentifier("onlineResult")
                Text("\(session.state.score) shared relic points").foregroundStyle(HeistTheme.gold)
                HStack(spacing: 12) {
                    if session.isHost { Button("Back to lobby") { session.rematch() }.buttonStyle(HeistButtonStyle(primary: true)).accessibilityIdentifier("onlineRematch") }
                    else { Text("Waiting for the host to return to the lobby").font(.callout).foregroundStyle(HeistTheme.muted) }
                    Button("Home") { session.leave() }.buttonStyle(HeistButtonStyle())
                }
            }.padding(24)
        }
    }
    private var connectionOverlay: some View {
        ZStack {
            HeistTheme.background.opacity(0.96).ignoresSafeArea()
            VStack(spacing: 18) {
                if session.connection == "reconnecting" { ProgressView().tint(HeistTheme.teal) }
                Text(session.connection == "reconnecting" ? "Reconnecting…" : "Room disconnected").font(.system(size: 27, weight: .bold, design: .rounded))
                Text(session.error ?? "The mission continues. Trying to restore your connection.").foregroundStyle(HeistTheme.muted).multilineTextAlignment(.center)
                Button("Home") { session.leave() }.buttonStyle(HeistButtonStyle(primary: true))
            }.padding(30)
        }
    }
}
