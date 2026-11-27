import SwiftUI

extension Operative {
    var color: Color {
        switch self {
        case .shade: return HeistTheme.teal
        case .echo: return Color(red: 0.70, green: 0.57, blue: 1)
        case .runner: return HeistTheme.gold
        }
    }
    var details: String {
        switch self {
        case .shade: return "Silent takedowns recharge in 20s. Other guards can still discover a downed sentinel."
        case .echo: return "A 4s hologram replays your last 2s of movement. Recharges in 18s. Takedowns make noise."
        case .runner: return "Two dash charges; each refills in 5s. Bag holds the mission’s bonus target. Takedowns make noise."
        }
    }
}

struct OperativePortrait: View {
    let operative: Operative
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle().fill(operative.color.opacity(0.08)).frame(width: s, height: s)
                Ellipse().fill(.black.opacity(0.3)).frame(width: s * 0.65, height: s * 0.12).offset(y: s * 0.37)
                HStack(spacing: s * 0.1) {
                    Capsule().fill(HeistTheme.background).frame(width: s * 0.16, height: s * 0.32)
                    Capsule().fill(HeistTheme.background).frame(width: s * 0.16, height: s * 0.32)
                }.offset(y: s * 0.22)
                RoundedRectangle(cornerRadius: s * 0.15).fill(operative.color.opacity(0.7))
                    .frame(width: s * 0.55, height: s * 0.55).offset(y: s * 0.04)
                Circle().fill(HeistTheme.background).overlay(Circle().stroke(operative.color, lineWidth: 3))
                    .frame(width: s * 0.50, height: s * 0.50).offset(y: -s * 0.18)
                Capsule().fill(operative.color).frame(width: s * 0.31, height: s * 0.07).offset(y: -s * 0.18)
                if operative == .echo {
                    Capsule().fill(operative.color).frame(width: 3, height: s * 0.2).offset(x: s * 0.23, y: -s * 0.38)
                    Circle().fill(operative.color).frame(width: s * 0.08, height: s * 0.08).offset(x: s * 0.23, y: -s * 0.48)
                }
                if operative == .runner {
                    Image(systemName: "bolt.fill").font(.system(size: s * 0.22)).foregroundStyle(HeistTheme.background).offset(y: s * 0.13)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }.accessibilityHidden(true)
    }
}

struct CharacterSelectionView: View {
    @ObservedObject var preferences: Preferences
    var back: () -> Void
    var body: some View {
        GeometryReader { geometry in
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Eyebrow(text: "BUILD YOUR CREW")
                        Text("Choose your operative").font(.system(size: 25, weight: .bold, design: .rounded))
                    }
                    Spacer()
                    Label("\(preferences.progress.totalStars) stars", systemImage: "star.fill").foregroundStyle(HeistTheme.gold).font(.system(size: 13, weight: .bold))
                        .accessibilityLabel("\(preferences.progress.totalStars) campaign stars")
                    Button(action: back) { Label("Back", systemImage: "chevron.left") }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("back")
                }
                ScrollView {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(Operative.allCases) { operative in
                            card(operative, compact: geometry.size.height < 350)
                        }
                    }
                    Text("Earn stars by escaping, meeting the bonus target and avoiding captures. Each mission’s best stars count once. All operatives can tap TAKEDOWN behind an unaware sentinel for an instant hit; they recover after 15s.")
                        .font(.system(size: 11)).foregroundStyle(HeistTheme.muted).fixedSize(horizontal: false, vertical: true).padding(.top, 7)
                }.scrollIndicators(.hidden)
            }.padding(.horizontal, 24).padding(.vertical, 16)
        }
    }

    private func card(_ operative: Operative, compact: Bool) -> some View {
        let unlocked = operative.isUnlocked(in: preferences.progress)
        let selected = operative == preferences.selectedOperative
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                OperativePortrait(operative: operative).frame(width: compact ? 48 : 64, height: compact ? 48 : 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(operative.name).font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(operative.color)
                    Text(operative.tagline).font(.system(size: 10)).foregroundStyle(HeistTheme.muted)
                }
            }
            Text(operative.details).font(.system(size: 12)).foregroundStyle(HeistTheme.muted)
                .frame(maxWidth: .infinity, minHeight: compact ? 62 : 72, alignment: .topLeading).fixedSize(horizontal: false, vertical: true)
            Button { preferences.select(operative) } label: {
                HStack(spacing: 5) {
                    Image(systemName: selected ? "checkmark.circle.fill" : unlocked ? "person.fill" : "lock.fill")
                    Text(selected ? "Selected" : unlocked ? "Select" : "\(preferences.progress.totalStars) / \(operative.requiredStars) stars")
                }.font(.system(size: 12, weight: .bold)).frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(unlocked ? HeistTheme.background : HeistTheme.muted)
                    .background(unlocked ? operative.color : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
            }.buttonStyle(.plain).disabled(!unlocked || selected)
                .accessibilityLabel("\(operative.name), \(selected ? "selected" : unlocked ? "select" : "requires \(operative.requiredStars) campaign stars")")
                .accessibilityIdentifier("select_\(operative.rawValue)")
        }.padding(14).frame(maxWidth: .infinity, alignment: .topLeading)
            .background(HeistTheme.panel, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selected ? operative.color : .white.opacity(0.08), lineWidth: selected ? 2 : 1))
    }
}
