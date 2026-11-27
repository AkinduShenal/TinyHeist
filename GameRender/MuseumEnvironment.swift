import SpriteKit
import UIKit

/// Static museum scenery is authored in 64-point tiles. Fixtures use the same solid grid as rules.
@MainActor
enum MuseumEnvironment {
    static func build(content: GameContent, floor: SKNode, walls: SKNode, lighting: SKNode) {
        let map = content.map
        let archive = map.id.contains("archive") || map.id.contains("lunar")
        let tint: UIColor? = map.id.contains("verdant") ? .init(red: 0.25, green: 0.53, blue: 0.39, alpha: 1) : map.id.contains("clockwork") ? .init(red: 0.62, green: 0.43, blue: 0.19, alpha: 1) : map.id.contains("lunar") ? .init(red: 0.22, green: 0.40, blue: 0.60, alpha: 1) : nil
        let stone = (0..<6).map { EnvironmentArt.floor(wood: false, variant: $0, archive: archive) }
        let wood = (0..<6).map { EnvironmentArt.floor(wood: true, variant: $0, archive: archive) }
        let wallTexture = EnvironmentArt.wall(archive: archive)
        let props = Dictionary(uniqueKeysWithValues: ["display", "bench", "plant", "shelf"].map { ($0, EnvironmentArt.prop($0, archive: archive)) })
        let paintings = (0..<3).map(EnvironmentArt.painting)
        let fixtures = Dictionary(uniqueKeysWithValues: (map.fixtures ?? []).map { ($0.cell, $0.kind) })
        let glow = ProceduralArt.glow()
        func center(_ x: Int, _ y: Int) -> CGPoint { CGPoint(x: (Double(x) + 0.5) * 64, y: -(Double(y) + 0.5) * 64) }
        func addGlow(at position: CGPoint, size: CGSize, color: UIColor, alpha: CGFloat) {
            let node = SKSpriteNode(texture: glow, color: color, size: size)
            node.colorBlendFactor = 1; node.alpha = alpha; node.blendMode = .add; node.position = position
            lighting.addChild(node)
        }
        for y in 0..<map.height {
            for x in 0..<map.width {
                let cell = Cell(x: x, y: y)
                let room = map.rooms?.first { $0.contains(cell) }
                let textures = room?.style == "wood" ? wood : stone
                let tile = SKSpriteNode(texture: textures[(x * 7 + y * 3) % textures.count], size: CGSize(width: 64, height: 64))
                if let tint { tile.color = tint; tile.colorBlendFactor = 0.17 }
                tile.position = center(x, y); floor.addChild(tile)
                guard !map.isFloor(cell) else { continue }
                if let kind = fixtures[cell], let texture = props[kind] {
                    let prop = SKSpriteNode(texture: texture, size: CGSize(width: 64, height: 64)); prop.position = center(x, y); walls.addChild(prop)
                } else {
                    let shadow = SKSpriteNode(color: .black.withAlphaComponent(0.38), size: CGSize(width: 76, height: 77))
                    shadow.position = CGPoint(x: tile.position.x + 5, y: tile.position.y - 9); floor.addChild(shadow)
                    let body = SKSpriteNode(texture: wallTexture, size: CGSize(width: 64.5, height: 64.5))
                    if let tint { body.color = tint; body.colorBlendFactor = 0.15 }
                    body.position = tile.position; walls.addChild(body)
                    // Exposed wall faces have a clear skirting and directional contact shadow.
                    if map.isFloor(Cell(x: x, y: y + 1)) {
                        let skirting = SKSpriteNode(color: archive ? UIColor(red: 0.2, green: 0.48, blue: 0.55, alpha: 1) : UIColor(red: 0.51, green: 0.41, blue: 0.26, alpha: 1), size: CGSize(width: 64, height: 5))
                        skirting.position = CGPoint(x: tile.position.x, y: tile.position.y - 28); walls.addChild(skirting)
                        if x % 4 == 2 {
                            let picture = SKSpriteNode(texture: paintings[x % 3], size: CGSize(width: 52, height: 39))
                            picture.position = CGPoint(x: tile.position.x, y: tile.position.y - 11); walls.addChild(picture)
                        }
                        if x % 5 == 1 {
                            let lamp = SKSpriteNode(color: .init(red: 0.95, green: 0.77, blue: 0.43, alpha: 1), size: CGSize(width: 16, height: 5))
                            lamp.position = CGPoint(x: tile.position.x, y: tile.position.y - 31); walls.addChild(lamp)
                            addGlow(at: CGPoint(x: tile.position.x, y: tile.position.y - 88), size: CGSize(width: 240, height: 290), color: archive ? .init(red: 0.35, green: 0.75, blue: 0.94, alpha: 1) : .init(red: 1, green: 0.74, blue: 0.39, alpha: 1), alpha: 0.32)
                        }
                    }
                }
            }
        }
        for room in map.rooms ?? [] {
            let center = CGPoint(x: (Double(room.x) + Double(room.width) / 2) * 64, y: -(Double(room.y) + Double(room.height) / 2) * 64)
            let carpet = SKShapeNode(rectOf: CGSize(width: CGFloat(room.width - 1) * 64, height: CGFloat(room.height - 1) * 64), cornerRadius: 5)
            carpet.position = center
            carpet.fillColor = archive ? .init(red: 0.07, green: 0.14, blue: 0.20, alpha: 0.16) : .init(red: 0.27, green: 0.12, blue: 0.12, alpha: 0.20)
            carpet.strokeColor = .init(red: 0.71, green: 0.56, blue: 0.31, alpha: 0.34); carpet.lineWidth = 1.7; floor.addChild(carpet)
            let inset = SKShapeNode(rectOf: CGSize(width: CGFloat(room.width - 1) * 64 - 9, height: CGFloat(room.height - 1) * 64 - 9), cornerRadius: 4)
            inset.strokeColor = carpet.strokeColor.withAlphaComponent(0.15); inset.lineWidth = 0.7; inset.position = center; floor.addChild(inset)
            let label = ProceduralArt.label(room.name, size: 11, color: .init(red: 0.82, green: 0.75, blue: 0.57, alpha: 0.55))
            label.position = CGPoint(x: center.x, y: -CGFloat(room.y + room.height) * 64 + 25); floor.addChild(label)
            addGlow(at: center, size: CGSize(width: CGFloat(room.width) * 90, height: CGFloat(room.height) * 95), color: archive ? .init(red: 0.4, green: 0.65, blue: 0.8, alpha: 1) : .init(red: 0.95, green: 0.77, blue: 0.54, alpha: 1), alpha: 0.13)
        }
        let entry = ProceduralArt.label("ENTRY", size: 10, color: .init(red: 0.36, green: 0.87, blue: 0.78, alpha: 0.8))
        entry.position = CGPoint(x: map.spawn.center.x * 64, y: -(map.spawn.center.y + 0.65) * 64); floor.addChild(entry)
    }
}
