import SwiftUI

struct MissionMinimap: View {
    let content: GameContent
    let state: GameState
    var body: some View {
        Canvas { context, size in
            let tile = min((size.width - 10) / CGFloat(content.map.width), (size.height - 10) / CGFloat(content.map.height))
            let origin = CGPoint(x: (size.width - CGFloat(content.map.width) * tile) / 2, y: 5)
            func rect(_ position: Vector2, scale: CGFloat = 1) -> CGRect {
                CGRect(x: origin.x + position.x * tile - tile * scale / 2, y: origin.y + position.y * tile - tile * scale / 2, width: tile * scale, height: tile * scale)
            }
            for y in 0..<content.map.height {
                for x in 0..<content.map.width where !content.map.isFloor(Cell(x: x, y: y)) {
                    context.fill(Path(rect(Cell(x: x, y: y).center)), with: .color(.white.opacity(0.2)))
                }
            }
            for relic in content.map.relics where !state.collected.contains(relic.id) {
                context.fill(Path(ellipseIn: rect(relic.cell.center, scale: 1.1)), with: .color(HeistTheme.gold))
            }
            for task in content.map.mechanics?.tasks ?? [] where state.world.puzzles[task.id]?.completed != true {
                context.fill(Path(rect(task.cell.center, scale: 1.2)), with: .color(.cyan))
            }
            for passage in content.map.mechanics?.passages ?? [] {
                for cell in [passage.a, passage.b] {
                    context.stroke(Path(ellipseIn: rect(cell.center, scale: 1.5)), with: .color(.purple), lineWidth: 1)
                }
            }
            if let repair = MissionSystems.repairTask(state: state, content: content) {
                context.fill(Path(rect(repair.cell.center, scale: 1.6)), with: .color(.blue))
            }
            context.fill(Path(rect(content.map.exit.center, scale: 1.2)), with: .color(HeistTheme.teal))
            context.fill(Path(ellipseIn: rect(state.player, scale: 1.7)), with: .color(.white))
        }
        .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.14)))
        .allowsHitTesting(false).accessibilityLabel("Mission overview. White: you. Gold: relics. Green: exit. Cyan: tasks. Violet: passages. Blue: active repair.")
    }
}
