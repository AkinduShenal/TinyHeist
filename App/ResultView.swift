import SwiftUI

struct ResultView: View {
    let session: GameSession
    var retry: () -> Void
    var next: (() -> Void)?
    var nextTitle: String?
    var random: () -> Void
    var home: () -> Void
    private var won: Bool { session.state.outcome == .escaped }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: won ? "A CLEAN GETAWAY" : "EVERY ATTEMPT TEACHES SOMETHING")
                        Text(won ? "Mission complete" : "Mission ended")
                            .font(.system(size: 30, weight: .bold, design: .rounded)).accessibilityIdentifier("resultTitle")
                        Text("\(session.content.map.name) · \(won ? "Relics secured" : session.state.outcome == .captured ? "Caught by the sentinel" : "Time ran out")")
                            .font(.system(size: 12)).foregroundStyle(HeistTheme.muted)
                    }
                    Spacer()
                    Image(systemName: won ? "checkmark.seal" : "moon.zzz").font(.system(size: 35)).foregroundStyle(won ? HeistTheme.teal : HeistTheme.danger)
                }
                Panel {
                    HStack(spacing: 36) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(won ? session.state.score : 0)").font(.system(size: 42, weight: .bold, design: .rounded)).foregroundStyle(HeistTheme.gold)
                            Text("BANKED RELIC POINTS").font(.system(size: 9, design: .monospaced)).foregroundStyle(HeistTheme.muted)
                            HStack(spacing: 5) {
                                ForEach(0..<3, id: \.self) { index in Image(systemName: index < session.state.stars ? "star.fill" : "star").foregroundStyle(index < session.state.stars ? HeistTheme.gold : HeistTheme.muted.opacity(0.3)) }
                            }.font(.system(size: 22)).padding(.top, 8)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .leading, spacing: 12) {
                            Label("\(session.state.remainingSeconds) seconds remaining", systemImage: "timer")
                            Label("\(session.state.strikes) capture strikes", systemImage: "shield.lefthalf.filled")
                            Label("\(session.operative.name) · \(session.state.takedownCount) takedowns", systemImage: "bolt.shield")
                            Text(won ? (session.state.score >= session.content.mission.bonusQuota ? "Bonus quota achieved" : "Try for \(session.content.mission.bonusQuota) points next time") : "Unbanked points: \(session.state.score). Try a different route.")
                                .foregroundStyle(won ? HeistTheme.teal : HeistTheme.muted)
                        }.font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                HStack(spacing: 12) {
                    Button(action: retry) { Label("Retry mission", systemImage: "arrow.clockwise").frame(maxWidth: .infinity) }
                        .buttonStyle(HeistButtonStyle(primary: next == nil)).accessibilityIdentifier("retry")
                    Button(action: home) { Label("Home", systemImage: "house").frame(maxWidth: .infinity) }
                        .buttonStyle(HeistButtonStyle()).accessibilityIdentifier("home")
                    if let next, won {
                        Button(action: next) { Label("Next mission", systemImage: "arrow.right").frame(maxWidth: .infinity) }
                            .buttonStyle(HeistButtonStyle(primary: true)).accessibilityIdentifier("nextMission")
                            .accessibilityHint(nextTitle ?? "Continue campaign")
                    } else {
                        Button(action: random) { Label("Random map", systemImage: "shuffle").frame(maxWidth: .infinity) }
                            .buttonStyle(HeistButtonStyle(primary: true)).accessibilityIdentifier("randomMap")
                    }
                }
            }.padding(26)
        }.scrollIndicators(.hidden)
    }
}
