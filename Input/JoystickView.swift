import SwiftUI

struct JoystickView: View {
    var onChange: (Vector2) -> Void
    @State private var offset = CGSize.zero
    private let radius: CGFloat = 42
    var body: some View {
        ZStack {
            Circle().fill(HeistTheme.panel.opacity(0.85))
            Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1)
            Circle().strokeBorder(.white.opacity(0.06), style: StrokeStyle(lineWidth: 1, dash: [3, 6])).padding(12)
            Image(systemName: "plus").font(.system(size: 40, weight: .ultraLight)).foregroundStyle(.white.opacity(0.08))
            Circle().fill(LinearGradient(colors: [Color(red: 0.42, green: 0.57, blue: 0.61), HeistTheme.panel], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Circle().strokeBorder(HeistTheme.teal.opacity(0.5)))
                .frame(width: 46, height: 46).shadow(color: .black.opacity(0.4), radius: 6, y: 3)
                .offset(offset)
        }
        .frame(width: 124, height: 124).contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { value in
            let vector = Vector2(Double(value.translation.width / radius), Double(value.translation.height / radius)).bounded
            offset = CGSize(width: vector.x * radius, height: vector.y * radius)
            onChange(vector)
        }.onEnded { _ in offset = .zero; onChange(.zero) })
        .onDisappear { onChange(.zero) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Movement joystick")
        .accessibilityHint("Drag in the direction you want to move. Release to stop.")
        .accessibilityIdentifier("joystick")
    }
}

struct HoldActionView: View {
    let title: String
    let enabled: Bool
    let progress: Double
    var onInstantAction: () -> Void
    var onHeld: (Bool) -> Void
    @State private var held = false
    @GestureState private var gestureActive = false
    private var instant: Bool { ["TAKEDOWN", "TASK", "REPAIR", "PASSAGE"].contains(title) }
    private var icon: String {
        switch title {
        case "TAKEDOWN": return "bolt.shield"
        case "TASK": return "puzzlepiece.extension"
        case "REPAIR": return "wrench.and.screwdriver"
        case "PASSAGE": return "arrow.left.arrow.right"
        case "EXTRACT": return "arrow.up.right.square"
        default: return "hand.draw"
        }
    }
    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: icon).font(.system(size: 24, weight: .medium))
            Text(title).font(.system(size: 11, weight: .bold, design: .monospaced)).tracking(1)
            if instant { Text("TAP").font(.system(size: 8, weight: .bold, design: .monospaced)) }
        }
        .foregroundStyle(enabled ? HeistTheme.background : HeistTheme.muted)
        .frame(width: 104, height: 88)
        .background(enabled ? HeistTheme.teal.opacity(held ? 0.7 : 1) : HeistTheme.panel, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(enabled ? HeistTheme.teal : .white.opacity(0.15)))
        .overlay(alignment: .bottom) {
            Capsule().fill(HeistTheme.gold).frame(width: 78 * progress, height: 3).padding(.bottom, 9)
        }
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .gesture(DragGesture(minimumDistance: 0).updating($gestureActive) { _, active, _ in active = true }.onChanged { _ in
            guard !held else { return }
            held = true
            if instant { onHeld(false); if enabled { onInstantAction() } }
            else { onHeld(true) }
        }.onEnded { _ in held = false; onHeld(false) })
        .onChange(of: gestureActive) { _, active in if !active { held = false; onHeld(false) } }
        .onDisappear { onHeld(false) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(instant ? "\(title.capitalized). Tap to use instantly." : "\(title.capitalized). Hold to use.")
        .accessibilityIdentifier("interact")
    }
}

struct StealthControls: View {
    @Binding var sneak: Bool
    let cooldownTicks: Int
    let charges: Int
    let maxCharges: Int
    let active: Bool
    var dash: () -> Void
    private var seconds: Int { (cooldownTicks + 29) / 30 }
    var body: some View {
        HStack(spacing: 8) {
            Button { sneak.toggle() } label: {
                VStack(spacing: 4) {
                    Image(systemName: "figure.walk").font(.system(size: 14, weight: .semibold))
                    Text(sneak ? "QUIET" : "SNEAK").font(.system(size: 8, weight: .bold, design: .monospaced))
                }.frame(width: 56, height: 48)
                    .foregroundStyle(sneak ? HeistTheme.background : .white)
                    .background(sneak ? HeistTheme.teal : HeistTheme.panel.opacity(0.94), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(sneak ? HeistTheme.teal : .white.opacity(0.16)))
            }.buttonStyle(.plain).accessibilityLabel("Sneak")
                .accessibilityValue(sneak ? "On" : "Off")
                .accessibilityHint("Tap to toggle quiet movement. Tap again to walk.")
                .accessibilityIdentifier("sneak")
            Button(action: dash) {
                VStack(spacing: 4) {
                    Image(systemName: "bolt.fill").font(.system(size: 14, weight: .semibold))
                    Text(charges > 0 ? (maxCharges > 1 ? "DASH \(charges)/\(maxCharges)" : "DASH") : "\(seconds)s").font(.system(size: 8, weight: .bold, design: .monospaced)).monospacedDigit().contentTransition(.identity)
                }.frame(width: 56, height: 48)
                    .foregroundStyle(charges == 0 || active ? HeistTheme.muted : HeistTheme.gold)
                    .background(HeistTheme.panel.opacity(0.94), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.16)))
                    .overlay(alignment: .bottom) {
                        Capsule().fill(HeistTheme.gold.opacity(0.7)).frame(width: 42 * max(0, 1 - Double(cooldownTicks) / 150), height: 2).padding(.bottom, 4)
                    }
            }.buttonStyle(.plain).disabled(charges == 0 || active)
                .accessibilityLabel("Dash").accessibilityValue(charges == 0 ? "\(seconds) seconds" : "\(charges) charges ready")
                .accessibilityHint("Burst forward. Loud noise attracts guards. Five-second cooldown.")
                .accessibilityIdentifier("dash")
        }
    }
}

struct OperativeAbilityView: View {
    let operative: Operative
    let cooldownTicks: Int
    let active: Bool
    let capacity: Int?
    var deploy: () -> Void
    var body: some View {
        Group {
            if operative == .echo {
                Button(action: deploy) {
                    VStack(spacing: 6) {
                        Image(systemName: "person.2.wave.2").font(.system(size: 20))
                        Text(active ? "ACTIVE" : cooldownTicks > 0 ? "\((cooldownTicks + 29) / 30)s" : "DECOY").font(.system(size: 8, weight: .bold, design: .monospaced)).monospacedDigit().contentTransition(.identity)
                    }.frame(width: 56, height: 88)
                        .foregroundStyle(cooldownTicks > 0 ? HeistTheme.muted : operative.color)
                        .background(HeistTheme.panel.opacity(0.94), in: RoundedRectangle(cornerRadius: 17))
                }.buttonStyle(.plain).disabled(cooldownTicks > 0 || active)
                    .accessibilityLabel("Deploy hologram").accessibilityIdentifier("operativeAbility")
                    .accessibilityValue(active ? "Active" : cooldownTicks > 0 ? "\((cooldownTicks + 29) / 30) seconds" : "Ready")
            } else {
                VStack(spacing: 7) {
                    Image(systemName: operative == .shade ? "speaker.slash.fill" : "bag.fill").font(.system(size: 20))
                    Text(operative == .shade ? "SILENT\nTAKEDOWN" : "BAG\n\(capacity ?? 0)").font(.system(size: 7, weight: .bold, design: .monospaced)).multilineTextAlignment(.center)
                }.frame(width: 56, height: 88).foregroundStyle(operative.color)
                    .background(HeistTheme.panel.opacity(0.94), in: RoundedRectangle(cornerRadius: 17))
                    .accessibilityLabel(operative == .shade ? "Silent takedown specialty" : "Loot capacity \(capacity ?? 0)")
            }
        }
    }
}
