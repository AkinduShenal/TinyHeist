import SwiftUI

@MainActor
struct PuzzleView<Session: PuzzleSession>: View {
    @ObservedObject var session: Session
    let task: TaskDefinition
    private let symbols = ["circle.fill", "diamond.fill", "triangle.fill", "star.fill"]
    private let names = ["Moon", "Relic", "Peak", "Star"]
    private var progress: PuzzleProgress { session.puzzleProgress }

    var body: some View {
        ZStack {
            HeistTheme.background.opacity(0.96).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Eyebrow(text: task.id == "__repair" ? "SYSTEM REPAIR" : "MISSION TASK")
                            Text(task.title).font(.system(size: 24, weight: .bold, design: .rounded)).accessibilityIdentifier("puzzleTitle")
                        }
                        Spacer()
                        Button { session.puzzlePause() } label: { Image(systemName: "pause.fill").frame(width: 44, height: 44) }
                            .buttonStyle(.plain).accessibilityLabel("Pause mission").accessibilityIdentifier("puzzlePause")
                        Button { session.closePuzzle() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
                            .buttonStyle(.plain).accessibilityLabel("Close puzzle").accessibilityIdentifier("closePuzzle")
                    }
                    switch task.kind {
                    case .sequence: sequence
                    case .switches: switches
                    case .dial: dial
                    }
                    Text(task.id == "__repair" ? "Restore the system early, or close and wait for its countdown." : "Complete once for +6 seconds, up to the mission time limit.")
                        .font(.system(size: 11)).foregroundStyle(HeistTheme.teal)
                    Label("Guards keep moving. Close the task to escape danger.", systemImage: "eye")
                        .font(.system(size: 11)).foregroundStyle(HeistTheme.gold)
                }.padding(22).frame(maxWidth: 640)
                    .background(HeistTheme.panel, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.12)))
                    .padding(18).frame(maxWidth: .infinity)
            }.scrollIndicators(.hidden)
        }
    }

    private var sequence: some View {
        VStack(spacing: 12) {
            Text("Repeat the symbols from left to right").font(.system(size: 13)).foregroundStyle(HeistTheme.muted)
            HStack(spacing: 22) {
                ForEach(Array(task.solution.enumerated()), id: \.offset) { index, symbol in
                    VStack(spacing: 6) {
                        Image(systemName: symbols[symbol]).font(.system(size: 23)).foregroundStyle(index < progress.step ? HeistTheme.teal : HeistTheme.gold)
                        Image(systemName: index < progress.step ? "checkmark.circle.fill" : "circle").font(.system(size: 11)).foregroundStyle(HeistTheme.teal)
                    }
                }
            }.accessibilityLabel("Target order: " + task.solution.map { names[$0] }.joined(separator: ", "))
            HStack(spacing: 12) {
                ForEach(0..<4, id: \.self) { index in
                    Button { session.puzzleChoice(index) } label: {
                        Image(systemName: symbols[index]).font(.system(size: 24)).frame(maxWidth: .infinity, minHeight: 54)
                    }.buttonStyle(HeistButtonStyle()).accessibilityLabel(names[index]).accessibilityIdentifier("puzzleChoice-\(index)")
                }
            }
            Text(progress.mistakes > 0 ? "\(progress.step) / \(task.solution.count) matched · A wrong symbol restarts the sequence" : "\(progress.step) / \(task.solution.count) matched")
                .font(.system(size: 11, design: .monospaced)).foregroundStyle(HeistTheme.muted).accessibilityIdentifier("puzzleProgress")
        }
    }

    private var switches: some View {
        VStack(spacing: 12) {
            Text("Set each switch to match the target above it").font(.system(size: 13)).foregroundStyle(HeistTheme.muted)
            HStack(spacing: 12) {
                ForEach(0..<4, id: \.self) { index in
                    let on = progress.switches & (1 << index) != 0
                    VStack(spacing: 8) {
                        Text("\(index + 1) · \(task.solution[index] == 1 ? "ON" : "OFF")").font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.gold)
                        Button { session.puzzleChoice(index) } label: {
                            VStack(spacing: 6) {
                                Image(systemName: on ? "switch.2" : "power").font(.system(size: 23))
                                Text(on ? "ON" : "OFF").font(.system(size: 11, weight: .bold, design: .monospaced))
                            }.frame(maxWidth: .infinity, minHeight: 60)
                        }.buttonStyle(HeistButtonStyle(primary: on)).accessibilityLabel("Switch \(index + 1)")
                            .accessibilityValue(on ? "On" : "Off").accessibilityIdentifier("puzzleChoice-\(index)")
                    }
                }
            }
        }
    }

    private var dial: some View {
        VStack(spacing: 12) {
            HStack(spacing: 24) {
                ZStack {
                    Circle().strokeBorder(HeistTheme.teal.opacity(0.3), lineWidth: 4)
                    ForEach(0..<4, id: \.self) { index in
                        Text("\(index + 1)").font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(index == task.solution[0] ? HeistTheme.gold : HeistTheme.muted)
                            .offset(x: sin(Double(index) * .pi / 2) * 36, y: -cos(Double(index) * .pi / 2) * 36)
                    }
                    Capsule().fill(HeistTheme.teal).frame(width: 3, height: 24).offset(y: -12)
                        .rotationEffect(.degrees(Double(progress.dial) * 90))
                    Circle().fill(HeistTheme.teal).frame(width: 7, height: 7)
                }.frame(width: 96, height: 96).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 7) {
                    Text("TARGET \(task.solution[0] + 1)").foregroundStyle(HeistTheme.gold)
                    Text("DIAL \(progress.dial + 1)").accessibilityIdentifier("dialValue")
                    Text("Rotate, then lock the alignment").font(.system(size: 11)).foregroundStyle(HeistTheme.muted)
                }.font(.system(size: 15, weight: .bold, design: .monospaced))
            }
            HStack(spacing: 12) {
                Button { session.puzzleChoice(0) } label: { Label("Left", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity) }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("puzzleChoice-0")
                Button { session.puzzleChoice(1) } label: { Label("Right", systemImage: "arrow.clockwise").frame(maxWidth: .infinity) }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("puzzleChoice-1")
                Button { session.puzzleChoice(2) } label: { Label("Lock", systemImage: "checkmark").frame(maxWidth: .infinity) }.buttonStyle(HeistButtonStyle(primary: true)).accessibilityIdentifier("puzzleChoice-2")
            }
            if progress.mistakes > 0 { Text("Check the target and align again").font(.system(size: 11)).foregroundStyle(HeistTheme.gold) }
        }
    }
}
