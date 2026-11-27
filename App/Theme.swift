import SwiftUI

enum HeistTheme {
    static let background = Color(red: 0.040, green: 0.065, blue: 0.096)
    static let panel = Color(red: 0.095, green: 0.143, blue: 0.184)
    static let teal = Color(red: 0.314, green: 0.788, blue: 0.737)
    static let gold = Color(red: 0.961, green: 0.773, blue: 0.420)
    static let danger = Color(red: 0.945, green: 0.427, blue: 0.459)
    static let muted = Color(red: 0.643, green: 0.690, blue: 0.741)
}

struct HeistButtonStyle: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .foregroundStyle(primary ? HeistTheme.background : .white)
            .padding(.horizontal, 18).frame(minHeight: 48)
            .background(primary ? HeistTheme.teal : HeistTheme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(primary ? 0.12 : 0.07)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct Eyebrow: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2.5).foregroundStyle(HeistTheme.teal)
    }
}

struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(22).background(HeistTheme.panel.opacity(0.85), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.07)))
    }
}
