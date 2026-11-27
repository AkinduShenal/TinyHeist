import SwiftUI

@MainActor
struct HomeView: View {
    let operative: Operative
    var solo: () -> Void
    var random: () -> Void
    var multiplayer: () -> Void
    var settings: () -> Void
    var characters: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 390
            let menuWidth = min(330, geometry.size.width * 0.43)
            ZStack(alignment: .leading) {
                backdrop(size: geometry.size)
                Image("HomeHeroShade")
                    .resizable().scaledToFit()
                    .frame(width: geometry.size.width * 0.64, height: geometry.size.height * 0.94)
                    .shadow(color: HeistTheme.teal.opacity(0.16), radius: 24, y: 8)
                    .position(x: geometry.size.width * 0.71, y: geometry.size.height * 0.52)
                    .accessibilityLabel("Shade, the Tiny Heist mascot, carrying a glowing relic")
                    .accessibilityIdentifier("homeHero")
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: -12) {
                        Text("TINY").foregroundStyle(.white)
                        Text("HEIST").foregroundStyle(HeistTheme.gold)
                    }
                    .font(.system(size: compact ? 64 : 76, weight: .black, design: .rounded)).tracking(-2)
                    .accessibilityElement(children: .ignore).accessibilityLabel("Tiny Heist")
                    Text("Make your escape.")
                        .font(.system(size: 17, weight: .medium)).foregroundStyle(.white.opacity(0.65)).padding(.top, 10)
                    Spacer(minLength: 18)
                    Button(action: random) {
                        HStack(spacing: 12) {
                            Image(systemName: "play.fill").font(.system(size: 19, weight: .bold))
                            Text("PLAY").font(.system(size: 23, weight: .black, design: .rounded)).tracking(2)
                            Spacer()
                            Image(systemName: "arrow.right").font(.system(size: 20, weight: .bold))
                        }.padding(.horizontal, 22).frame(height: compact ? 58 : 64)
                            .foregroundStyle(HeistTheme.background)
                            .background(LinearGradient(colors: [Color(red: 1, green: 0.85, blue: 0.57), HeistTheme.gold], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 19))
                            .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(.white.opacity(0.28)))
                            .shadow(color: HeistTheme.gold.opacity(0.2), radius: 18, y: 7)
                    }.buttonStyle(.plain).accessibilityIdentifier("randomStart")
                        .accessibilityLabel("Play").accessibilityHint("Start a solo mission on a random map")
                    HStack(spacing: 12) {
                        menuButton("Maps", symbol: "square.grid.2x2", id: "soloMissions", action: solo)
                        menuButton("Multiplayer", symbol: "person.2.fill", id: "multiplayer", action: multiplayer)
                    }.padding(.top, 12)
                }
                .frame(width: menuWidth).padding(.leading, 26).padding(.vertical, compact ? 24 : 28)
                VStack {
                    HStack {
                        Spacer()
                        Button(action: characters) {
                            Image(systemName: "person.crop.square").font(.system(size: 21, weight: .medium))
                                .foregroundStyle(.white.opacity(0.8)).frame(width: 48, height: 48)
                                .background(.white.opacity(0.06), in: Circle())
                                .overlay(Circle().strokeBorder(.white.opacity(0.1)))
                        }.buttonStyle(.plain).accessibilityLabel("Crew").accessibilityValue(operative.name).accessibilityIdentifier("characters")
                        Button(action: settings) {
                            Image(systemName: "gearshape.fill").font(.system(size: 21, weight: .medium))
                                .foregroundStyle(.white.opacity(0.8)).frame(width: 48, height: 48)
                                .background(.white.opacity(0.06), in: Circle())
                                .overlay(Circle().strokeBorder(.white.opacity(0.1)))
                        }.buttonStyle(.plain).accessibilityLabel("Settings").accessibilityIdentifier("settings")
                    }
                    Spacer()
                }.padding(.top, 12).padding(.trailing, 16)
            }
        }
    }

    private func menuButton(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.system(size: 14, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
                .foregroundStyle(.white.opacity(0.85))
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(.white.opacity(0.11)))
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private func backdrop(size: CGSize) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.025, green: 0.05, blue: 0.075), Color(red: 0.035, green: 0.10, blue: 0.13)], startPoint: .leading, endPoint: .trailing)
            RadialGradient(colors: [HeistTheme.teal.opacity(0.24), .clear], center: UnitPoint(x: 0.74, y: 0.5), startRadius: 0, endRadius: size.height * 0.75)
            Circle().stroke(HeistTheme.teal.opacity(0.07), lineWidth: 1)
                .frame(width: size.height * 0.86, height: size.height * 0.86)
                .position(x: size.width * 0.72, y: size.height * 0.51)
            Ellipse().fill(HeistTheme.teal.opacity(0.10))
                .overlay(Ellipse().strokeBorder(HeistTheme.teal.opacity(0.15), lineWidth: 1))
                .frame(width: size.width * 0.39, height: size.height * 0.085)
                .position(x: size.width * 0.71, y: size.height * 0.9)
            Canvas { context, canvas in
                for (x, y, radius) in [(0.53, 0.18, 1.5), (0.87, 0.24, 2.0), (0.95, 0.67, 1.3), (0.52, 0.77, 1.2), (0.80, 0.83, 1.5)] {
                    let dot = CGRect(x: canvas.width * x, y: canvas.height * y, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: dot), with: .color(HeistTheme.gold.opacity(0.4)))
                }
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}
