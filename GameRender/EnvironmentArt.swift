import SpriteKit
import UIKit

/// Reusable 128 px material/prop textures, generated once per scene, with original local drawing.
@MainActor
enum EnvironmentArt {
    static func texture(_ draw: (CGContext) -> Void) -> SKTexture {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: format).image { draw($0.cgContext) })
    }

    static func floor(wood: Bool, variant: Int, archive: Bool) -> SKTexture {
        texture { cg in
            var rng = SeededRandom(seed: UInt64(variant + (wood ? 300 : 90)))
            let base = wood ? UIColor(red: 0.23, green: 0.17, blue: 0.13, alpha: 1) : UIColor(red: archive ? 0.17 : 0.24, green: 0.25, blue: archive ? 0.30 : 0.27, alpha: 1)
            base.setFill(); cg.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
            if wood {
                for board in 0..<4 {
                    let shade = CGFloat(rng.unit() * 0.05)
                    UIColor(red: 0.22 + shade, green: 0.16 + shade, blue: 0.115 + shade, alpha: 1).setFill()
                    cg.fill(CGRect(x: board * 32, y: 0, width: 31, height: 128))
                    for _ in 0..<14 {
                        UIColor(white: rng.unit() > 0.5 ? 1 : 0, alpha: 0.06).setStroke(); cg.setLineWidth(0.5)
                        let x = Double(board * 32) + rng.unit() * 30
                        cg.move(to: CGPoint(x: x, y: 0)); cg.addCurve(to: CGPoint(x: x + 1, y: 128), control1: CGPoint(x: x + 5, y: 40), control2: CGPoint(x: x - 4, y: 85)); cg.strokePath()
                    }
                    UIColor(white: 0, alpha: 0.25).setStroke(); cg.move(to: CGPoint(x: board * 32, y: (variant % 3 + 1) * 32)); cg.addLine(to: CGPoint(x: board * 32 + 32, y: (variant % 3 + 1) * 32)); cg.strokePath()
                }
            } else {
                for _ in 0..<6 {
                    cg.setStrokeColor(UIColor(white: 0.8, alpha: 0.035 + rng.unit() * 0.045).cgColor)
                    cg.setLineWidth(0.4 + rng.unit() * 1.2)
                    let y = rng.unit() * 128
                    cg.move(to: CGPoint(x: -10, y: y)); cg.addCurve(to: CGPoint(x: 140, y: y + 50), control1: CGPoint(x: 35, y: y - 20), control2: CGPoint(x: 90, y: y + 65)); cg.strokePath()
                }
                UIColor(white: 0, alpha: 0.35).setStroke(); cg.setLineWidth(2); cg.stroke(CGRect(x: 0.5, y: 0.5, width: 127, height: 127))
                UIColor(white: 1, alpha: 0.08).setStroke(); cg.setLineWidth(0.7); cg.stroke(CGRect(x: 2.5, y: 2.5, width: 123, height: 123))
            }
            for _ in 0..<480 {
                UIColor(white: rng.unit() > 0.5 ? 1 : 0, alpha: rng.unit() * 0.055).setFill()
                cg.fill(CGRect(x: rng.unit() * 128, y: rng.unit() * 128, width: 0.7, height: 0.7))
            }
        }
    }

    static func wall(archive: Bool) -> SKTexture {
        texture { cg in
            let colors = archive ? [UIColor(red: 0.24, green: 0.31, blue: 0.36, alpha: 1), UIColor(red: 0.10, green: 0.15, blue: 0.20, alpha: 1)] : [UIColor(red: 0.47, green: 0.44, blue: 0.37, alpha: 1), UIColor(red: 0.22, green: 0.23, blue: 0.22, alpha: 1)]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors.map(\.cgColor) as CFArray, locations: [0, 1]) {
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
            }
            UIColor(white: 0, alpha: 0.17).setStroke(); cg.setLineWidth(1)
            for y in stride(from: 24, to: 128, by: 26) {
                cg.move(to: CGPoint(x: 0, y: y)); cg.addLine(to: CGPoint(x: 128, y: y)); cg.strokePath()
                let x = y % 52 == 24 ? 43 : 91
                cg.move(to: CGPoint(x: x, y: y)); cg.addLine(to: CGPoint(x: x, y: y + 26)); cg.strokePath()
            }
            UIColor(red: 0.65, green: 0.58, blue: 0.40, alpha: archive ? 0.25 : 0.55).setFill()
            cg.fill(CGRect(x: 0, y: 3, width: 128, height: 5))
            UIColor(white: 1, alpha: 0.18).setFill(); cg.fill(CGRect(x: 0, y: 1, width: 128, height: 2))
            UIColor(white: 0, alpha: 0.4).setFill(); cg.fill(CGRect(x: 0, y: 114, width: 128, height: 14))
        }
    }

    static func prop(_ kind: String, archive: Bool) -> SKTexture {
        texture { cg in
            func box(_ rect: CGRect, _ color: UIColor, radius: CGFloat = 4) {
                color.setFill(); UIBezierPath(roundedRect: rect, cornerRadius: radius).fill()
            }
            cg.setShadow(offset: CGSize(width: 7, height: 11), blur: 10, color: UIColor.black.withAlphaComponent(0.7).cgColor)
            box(CGRect(x: 10, y: 14, width: 108, height: 98), UIColor(red: 0.11, green: 0.12, blue: 0.13, alpha: 1))
            cg.setShadow(offset: .zero, blur: 0, color: nil)
            switch kind {
            case "plant":
                box(CGRect(x: 43, y: 40, width: 48, height: 48), UIColor(red: 0.39, green: 0.28, blue: 0.18, alpha: 1), radius: 24)
                for i in 0..<9 {
                    cg.saveGState(); cg.translateBy(x: 64, y: 63); cg.rotate(by: CGFloat(i) * .pi * 2 / 9)
                    UIColor(red: 0.12 + Double(i % 3) * 0.02, green: 0.27 + Double(i % 2) * 0.07, blue: 0.19, alpha: 1).setFill()
                    cg.fillEllipse(in: CGRect(x: -12, y: -51, width: 25, height: 55)); cg.restoreGState()
                }
            case "bench":
                for y in [30, 84] { box(CGRect(x: 20, y: y, width: 88, height: 12), .black) }
                box(CGRect(x: 12, y: 30, width: 104, height: 65), UIColor(red: 0.28, green: 0.16, blue: 0.11, alpha: 1), radius: 7)
                for y in stride(from: 34, to: 92, by: 14) { box(CGRect(x: 16, y: y, width: 96, height: 11), UIColor(red: 0.40, green: 0.27, blue: 0.17, alpha: 1), radius: 2) }
                box(CGRect(x: 18, y: 34, width: 4, height: 57), UIColor(white: 0.6, alpha: 0.5), radius: 1)
            case "shelf":
                box(CGRect(x: 13, y: 13, width: 102, height: 102), UIColor(red: 0.27, green: 0.20, blue: 0.15, alpha: 1))
                for row in 0..<3 {
                    for book in 0..<9 {
                        let colors: [UIColor] = [.init(red: 0.32, green: 0.41, blue: 0.43, alpha: 1), .init(red: 0.48, green: 0.30, blue: 0.22, alpha: 1), .init(red: 0.46, green: 0.42, blue: 0.28, alpha: 1)]
                        box(CGRect(x: 21 + book * 10, y: 20 + row * 31, width: 7, height: 23), colors[(book + row) % 3], radius: 1)
                    }
                    box(CGRect(x: 16, y: 44 + row * 31, width: 96, height: 4), UIColor(red: 0.52, green: 0.39, blue: 0.24, alpha: 1), radius: 1)
                }
            default:
                box(CGRect(x: 13, y: 13, width: 102, height: 102), UIColor(red: 0.34, green: 0.31, blue: 0.25, alpha: 1))
                box(CGRect(x: 20, y: 20, width: 88, height: 88), UIColor(red: 0.12, green: 0.17, blue: 0.19, alpha: 1))
                box(CGRect(x: 46, y: 40, width: 36, height: 49), UIColor(red: 0.69, green: 0.59, blue: 0.38, alpha: 1), radius: 16)
                UIColor(red: 0.56, green: 0.85, blue: 0.87, alpha: 0.14).setFill(); cg.fill(CGRect(x: 22, y: 22, width: 84, height: 84))
                UIColor(white: 1, alpha: 0.21).setStroke(); cg.setLineWidth(2); cg.stroke(CGRect(x: 22, y: 22, width: 84, height: 84))
                cg.setLineWidth(8); cg.move(to: CGPoint(x: 27, y: 78)); cg.addLine(to: CGPoint(x: 78, y: 27)); cg.strokePath()
                cg.setLineWidth(2); cg.move(to: CGPoint(x: 42, y: 98)); cg.addLine(to: CGPoint(x: 99, y: 41)); cg.strokePath()
            }
        }
    }

    static func painting(variant: Int) -> SKTexture {
        texture { cg in
            UIColor(red: 0.44, green: 0.33, blue: 0.18, alpha: 1).setFill(); cg.fill(CGRect(x: 8, y: 20, width: 112, height: 88))
            UIColor(red: 0.07, green: 0.12, blue: 0.16, alpha: 1).setFill(); cg.fill(CGRect(x: 15, y: 27, width: 98, height: 74))
            UIColor(red: 0.37, green: 0.49, blue: 0.45, alpha: 1).setFill()
            cg.move(to: CGPoint(x: 15, y: 90)); cg.addLine(to: CGPoint(x: 50, y: 49 + variant % 3 * 8)); cg.addLine(to: CGPoint(x: 113, y: 94)); cg.closePath(); cg.fillPath()
            UIColor(red: 0.85, green: 0.66, blue: 0.37, alpha: 1).setFill(); cg.fillEllipse(in: CGRect(x: 76, y: 36, width: 19, height: 19))
            UIColor(white: 1, alpha: 0.14).setStroke(); cg.setLineWidth(2); cg.stroke(CGRect(x: 10, y: 22, width: 108, height: 84))
        }
    }
}
