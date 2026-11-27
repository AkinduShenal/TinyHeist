import SpriteKit
import UIKit

/// All art is original, generated locally and seeded. No asset downloads or runtime AI.
@MainActor
enum ProceduralArt {
    static let sourceScale: CGFloat = 64

    /// Bake unit-tile vectors into 64-point source art before SpriteKit rasterizes them.
    /// Scaling sub-point shapes/fonts directly produces blurred silhouettes and illegible labels.
    static func bake(_ node: SKNode) {
        node.position = CGPoint(x: node.position.x * sourceScale, y: node.position.y * sourceScale)
        if let shape = node as? SKShapeNode {
            var transform = CGAffineTransform(scaleX: sourceScale, y: sourceScale)
            shape.path = shape.path?.copy(using: &transform)
            shape.lineWidth *= sourceScale
        } else if let label = node as? SKLabelNode {
            label.fontSize *= sourceScale
        } else if let sprite = node as? SKSpriteNode {
            sprite.size = CGSize(width: sprite.size.width * sourceScale, height: sprite.size.height * sourceScale)
        }
        node.children.forEach(bake)
    }

    static func floor(variant: Int) -> SKTexture {
        var random = SeededRandom(seed: UInt64(variant + 81))
        let image = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { context in
            let cg = context.cgContext
            let tint = CGFloat(random.unit() * 0.022)
            UIColor(red: 0.105 + tint, green: 0.16 + tint, blue: 0.19 + tint, alpha: 1).setFill()
            cg.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
            for _ in 0..<150 {
                let alpha = random.unit() * 0.06
                UIColor(white: random.unit() > 0.5 ? 1 : 0, alpha: alpha).setFill()
                cg.fill(CGRect(x: random.unit() * 64, y: random.unit() * 64, width: 1, height: 1))
            }
            UIColor(white: 0, alpha: 0.28).setStroke(); cg.setLineWidth(1)
            cg.stroke(CGRect(x: 0.5, y: 0.5, width: 63, height: 63))
            UIColor(white: 1, alpha: 0.028).setStroke()
            cg.stroke(CGRect(x: 3, y: 3, width: 58, height: 58))
            if variant % 4 == 0 {
                cg.move(to: CGPoint(x: 6, y: 59)); cg.addLine(to: CGPoint(x: 42, y: 24)); cg.addLine(to: CGPoint(x: 60, y: 20)); cg.strokePath()
            }
        }
        return SKTexture(image: image)
    }

    static func glow() -> SKTexture {
        SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { context in
            let colors = [UIColor.white.withAlphaComponent(0.55).cgColor, UIColor.white.withAlphaComponent(0.08).cgColor, UIColor.clear.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.35, 1]) {
                context.cgContext.drawRadialGradient(gradient, startCenter: CGPoint(x: 64, y: 64), startRadius: 0, endCenter: CGPoint(x: 64, y: 64), endRadius: 64, options: [])
            }
        })
    }

    static func rounded(_ size: CGSize, color: UIColor, radius: CGFloat = 3) -> SKShapeNode {
        let node = SKShapeNode(rectOf: size, cornerRadius: radius)
        node.fillColor = color; node.strokeColor = .clear
        return node
    }

    static func label(_ text: String, size: CGFloat, color: UIColor) -> SKLabelNode {
        let node = SKLabelNode(fontNamed: "Menlo-Bold")
        node.text = text; node.fontSize = size; node.fontColor = color
        node.verticalAlignmentMode = .center
        return node
    }
}

@MainActor
final class CharacterNode: SKNode {
    private let figure = SKNode()
    private let leftFoot: SKShapeNode
    private let rightFoot: SKShapeNode
    private let isGuard: Bool

    init(guardCharacter: Bool, operative: Operative = .shade) {
        isGuard = guardCharacter
        leftFoot = ProceduralArt.rounded(CGSize(width: 0.15, height: 0.25), color: UIColor(red: 0.035, green: 0.05, blue: 0.07, alpha: 1), radius: 0.05)
        rightFoot = ProceduralArt.rounded(CGSize(width: 0.15, height: 0.25), color: UIColor(red: 0.035, green: 0.05, blue: 0.07, alpha: 1), radius: 0.05)
        super.init()
        let shadow = SKShapeNode(ellipseOf: CGSize(width: 0.65, height: 0.35))
        shadow.fillColor = .black.withAlphaComponent(0.5); shadow.strokeColor = .clear; shadow.position = CGPoint(x: 0.05, y: -0.2)
        addChild(shadow); addChild(figure)
        leftFoot.position = CGPoint(x: -0.13, y: -0.17); rightFoot.position = CGPoint(x: 0.13, y: -0.17)
        figure.addChild(leftFoot); figure.addChild(rightFoot)
        let suit: UIColor = switch operative {
        case .shade: UIColor(red: 0.15, green: 0.51, blue: 0.50, alpha: 1)
        case .echo: UIColor(red: 0.48, green: 0.35, blue: 0.78, alpha: 1)
        case .runner: UIColor(red: 0.78, green: 0.52, blue: 0.17, alpha: 1)
        }
        let tint = guardCharacter ? UIColor(red: 0.68, green: 0.28, blue: 0.32, alpha: 1) : suit
        let body = ProceduralArt.rounded(CGSize(width: 0.44, height: 0.42), color: tint, radius: 0.12)
        body.lineWidth = 0.025; body.strokeColor = tint.withAlphaComponent(0.8); figure.addChild(body)
        for x: CGFloat in [-0.28, 0.28] {
            let arm = ProceduralArt.rounded(CGSize(width: 0.14, height: 0.27), color: tint, radius: 0.05)
            arm.position = CGPoint(x: x, y: 0.02); arm.zRotation = x < 0 ? -0.25 : 0.25; figure.addChild(arm)
        }
        let hood = SKShapeNode(circleOfRadius: 0.21)
        hood.fillColor = guardCharacter ? UIColor(red: 0.13, green: 0.17, blue: 0.22, alpha: 1) : UIColor(red: 0.07, green: 0.17, blue: 0.20, alpha: 1)
        hood.strokeColor = tint; hood.lineWidth = 0.035; hood.position.y = 0.09; figure.addChild(hood)
        let visor = ProceduralArt.rounded(CGSize(width: 0.25, height: 0.065), color: guardCharacter ? .init(red: 1, green: 0.7, blue: 0.4, alpha: 1) : .init(red: 0.5, green: 0.95, blue: 0.86, alpha: 1), radius: 0.02)
        visor.position.y = 0.23; figure.addChild(visor)
        if !guardCharacter && operative == .echo {
            let aerial = ProceduralArt.rounded(CGSize(width: 0.035, height: 0.24), color: .init(red: 0.8, green: 0.7, blue: 1, alpha: 1), radius: 0.01)
            aerial.position = CGPoint(x: 0.23, y: 0.24); figure.addChild(aerial)
        }
        if !guardCharacter && operative == .runner {
            let harness = ProceduralArt.rounded(CGSize(width: 0.34, height: 0.06), color: .init(red: 0.2, green: 0.15, blue: 0.09, alpha: 1), radius: 0.015)
            harness.position.y = -0.12; figure.addChild(harness)
        }
        ProceduralArt.bake(self)
    }
    required init?(coder: NSCoder) { nil }

    func render(position: Vector2, facing: Vector2, tile: CGFloat, tick: Int, moving: Bool, reducedMotion: Bool) {
        self.position = CGPoint(x: position.x * tile, y: -position.y * tile)
        setScale(tile / ProceduralArt.sourceScale)
        figure.zRotation = CGFloat(atan2(-facing.y, facing.x) - .pi / 2)
        let gait = moving && !reducedMotion ? sin(Double(tick) * 0.65) * 0.07 : 0
        leftFoot.position.y = (-0.17 + gait) * ProceduralArt.sourceScale
        rightFoot.position.y = (-0.17 - gait) * ProceduralArt.sourceScale
    }
}
