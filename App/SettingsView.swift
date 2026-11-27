import SwiftUI

struct SettingsView: View {
    @ObservedObject var preferences: Preferences
    @ObservedObject var audio: GameAudio
    var back: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: "PLAY YOUR WAY")
                        Text("Settings").font(.system(size: 30, weight: .bold, design: .rounded))
                    }
                    Spacer()
                    Button(action: back) { Label("Back", systemImage: "chevron.left") }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("back")
                }
                Panel {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack { Text("Sound effects"); Spacer(); Text("\(Int(preferences.effectsVolume * 100))%").foregroundStyle(HeistTheme.teal) }
                            Slider(value: $preferences.effectsVolume, in: 0...1).accessibilityLabel("Sound effects volume").accessibilityIdentifier("effectsVolume")
                            HStack { Text("Ambience"); Spacer(); Text("\(Int(preferences.ambienceVolume * 100))%").foregroundStyle(HeistTheme.teal) }
                            Slider(value: $preferences.ambienceVolume, in: 0...1).accessibilityLabel("Ambience volume").accessibilityIdentifier("ambienceVolume")
                        }.font(.system(size: 13))
                        Toggle("Haptic feedback", isOn: $preferences.haptics).accessibilityIdentifier("hapticsToggle")
                        Divider().overlay(.white.opacity(0.08))
                        Toggle("Reduced motion", isOn: $preferences.reducedMotion).accessibilityIdentifier("reducedMotionToggle")
                        Text("System Reduce Motion is also respected. Haptics require supported iPhone hardware.")
                            .font(.system(size: 11)).foregroundStyle(HeistTheme.muted)
                    }.tint(HeistTheme.teal)
                }
                if audio.unavailable { Text("Some audio is unavailable on the current route. Gameplay and visual alerts still work.").font(.system(size: 12)).foregroundStyle(HeistTheme.gold) }
                Text("OFFLINE CAMPAIGN · ORIGINAL ART").font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(1).foregroundStyle(HeistTheme.teal)
                Text("Original, locally generated artwork. No ads, accounts or network connection required. Original footsteps, alert cues and ambience are generated locally. Sound respects Silent Mode and mixes with other audio.")
                    .font(.system(size: 12)).foregroundStyle(HeistTheme.muted).fixedSize(horizontal: false, vertical: true)
            }.padding(26)
        }.scrollIndicators(.hidden)
    }
}
