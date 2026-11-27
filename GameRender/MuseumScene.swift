import SpriteKit
import UIKit

/// Rendering only: the scene consumes snapshots and forwards its clock to the session.
@MainActor
final class MuseumScene: SKScene {
    private let content: GameContent
    private let world = SKNode()
    private let floorLayer = SKNode()
    private let wallLayer = SKNode()
    private let lightingLayer = SKNode()
    private let followCamera = SKCameraNode()
    private var cameraReady = false
    private var previousFrame: TimeInterval?
    private let entityLayer = SKNode()
    private let cones = SKNode()
    private let player: CharacterNode
    private let decoy = CharacterNode(guardCharacter: false, operative: .echo)
    private var guards: [String: CharacterNode] = [:]
    private var vision: [String: SKShapeNode] = [:]
    private var guardLabels: [String: SKLabelNode] = [:]
    private var noiseRings: [SKShapeNode] = []
    private var dashTrail: [SKShapeNode] = []
    private var recentPositions: [Vector2] = []
    private var relics: [String: SKNode] = [:]
    private var systemMarkers: [String: (node: SKNode, cell: Cell)] = [:]
    private var exitNode = SKNode()
    private var tile: CGFloat = 28
    private var previousPlayer = Vector2.zero
    private var previousGuardPositions: [String: Vector2] = [:]
    private var lastTick = -1
    private var hasBuilt = false
    var session: (any MuseumSession)?
    private var teammateNodes: [String: CharacterNode] = [:]
    private var teammateLabels: [String: SKLabelNode] = [:]
    private var teammateDecoys: [String: CharacterNode] = [:]
    var reducedMotion = false
    var preview = false
    private let glowTexture = ProceduralArt.glow()

    init(content: GameContent, preview: Bool = false, operative: Operative = .shade) {
        self.content = content; self.preview = preview
        player = CharacterNode(guardCharacter: false, operative: operative)
        super.init(size: CGSize(width: 844, height: 390))
        scaleMode = .resizeFill
        backgroundColor = UIColor(red: 0.04, green: 0.065, blue: 0.096, alpha: 1)
    }
    required init?(coder: NSCoder) { nil }

    override func didMove(to view: SKView) {
        guard !hasBuilt else { return }
        hasBuilt = true
        addChild(world)
        world.addChild(floorLayer); world.addChild(lightingLayer); world.addChild(wallLayer); world.addChild(cones); world.addChild(entityLayer)
        if !preview { addChild(followCamera); camera = followCamera }
        floorLayer.zPosition = 0; lightingLayer.zPosition = 1; cones.zPosition = 2; wallLayer.zPosition = 4; entityLayer.zPosition = 5
        buildMap(); layoutMap()
        render(GameSimulation(content: content).state)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        if hasBuilt { layoutMap(); lastTick = -1 }
    }

    private func layoutMap() {
        if preview {
            tile = min((size.width - 20) / CGFloat(content.map.width), (size.height - 20) / CGFloat(content.map.height))
            world.position = CGPoint(x: (size.width - CGFloat(content.map.width) * tile) / 2, y: (size.height + CGFloat(content.map.height) * tile) / 2)
        } else {
            // A readable world scale, independent of the number of rooms in a level.
            tile = size.height < 380 ? 44 : 48
            world.position = .zero
            cameraReady = false
        }
        floorLayer.setScale(tile / ProceduralArt.sourceScale)
        wallLayer.setScale(tile / ProceduralArt.sourceScale)
        lightingLayer.setScale(tile / ProceduralArt.sourceScale)
        for (id, node) in relics {
            if let definition = content.map.relics.first(where: { $0.id == id }) {
                node.position = point(definition.cell.center); node.setScale(tile / ProceduralArt.sourceScale)
            }
        }
        exitNode.position = point(content.map.exit.center); exitNode.setScale(tile / ProceduralArt.sourceScale)
        for marker in systemMarkers.values { marker.node.position = point(marker.cell.center); marker.node.setScale(tile / ProceduralArt.sourceScale) }
    }

    private func point(_ p: Vector2) -> CGPoint { CGPoint(x: p.x * tile, y: -p.y * tile) }

    private func buildMap() {
        let map = content.map
        MuseumEnvironment.build(content: content, floor: floorLayer, walls: wallLayer, lighting: lightingLayer)
        let exhibitTexture = EnvironmentArt.prop("display", archive: map.id.contains("archive") || map.id.contains("lunar"))
        for relic in map.relics {
            let node = SKNode()
            let glow = SKSpriteNode(texture: glowTexture, color: .init(red: 1, green: 0.7, blue: 0.25, alpha: 1), size: CGSize(width: 2.8, height: 2.8))
            glow.colorBlendFactor = 1; glow.alpha = 0.38; node.addChild(glow)
            let plinth = SKSpriteNode(texture: exhibitTexture, size: CGSize(width: 0.88, height: 0.88))
            node.addChild(plinth)
            let diamond = SKShapeNode(rectOf: CGSize(width: 0.24, height: 0.24), cornerRadius: 0.02)
            diamond.zRotation = .pi / 4; diamond.fillColor = .init(red: 1, green: 0.8, blue: 0.4, alpha: 1); diamond.strokeColor = .init(white: 1, alpha: 0.8); diamond.lineWidth = 0.02; node.addChild(diamond)
            let value = ProceduralArt.label("\(relic.value)", size: 0.23, color: .init(red: 0.95, green: 0.8, blue: 0.5, alpha: 1))
            value.position.y = -0.57; node.addChild(value)
            ProceduralArt.bake(node)
            entityLayer.addChild(node); relics[relic.id] = node
        }
        exitNode = SKNode()
        let exitGlow = SKSpriteNode(texture: glowTexture, color: .init(red: 0.2, green: 0.9, blue: 0.6, alpha: 1), size: CGSize(width: 2.6, height: 2.6))
        exitGlow.colorBlendFactor = 1; exitGlow.alpha = 0.35; exitNode.addChild(exitGlow)
        let rune = ProceduralArt.rounded(CGSize(width: 0.75, height: 0.75), color: .init(red: 0.12, green: 0.35, blue: 0.29, alpha: 1), radius: 0.08)
        rune.strokeColor = .init(red: 0.3, green: 0.85, blue: 0.65, alpha: 1); rune.lineWidth = 0.04; exitNode.addChild(rune)
        let arrow = ProceduralArt.label("↗", size: 0.55, color: .init(red: 0.55, green: 1, blue: 0.78, alpha: 1))
        arrow.name = "exitSymbol"
        exitNode.addChild(arrow)
        let exitLabel = ProceduralArt.label("EXIT", size: 0.19, color: .init(red: 0.4, green: 0.9, blue: 0.7, alpha: 1))
        exitLabel.position.y = -0.62; exitNode.addChild(exitLabel)
        ProceduralArt.bake(exitNode); entityLayer.addChild(exitNode)
        for task in map.mechanics?.tasks ?? [] {
            addSystemMarker(id: "task:" + task.id, cell: task.cell, color: .cyan, symbol: task.kind == .dial ? "◉" : task.kind == .switches ? "ϟ" : "◇", label: "TASK")
        }
        for passage in map.mechanics?.passages ?? [] {
            addSystemMarker(id: "passage:" + passage.id + ":a", cell: passage.a, color: .init(red: 0.72, green: 0.48, blue: 1, alpha: 1), symbol: "⇄", label: passage.name.uppercased())
            addSystemMarker(id: "passage:" + passage.id + ":b", cell: passage.b, color: .init(red: 0.72, green: 0.48, blue: 1, alpha: 1), symbol: "⇄", label: passage.name.uppercased())
        }
        for cell in Set((map.mechanics?.sabotages ?? []).map(\.console)) {
            addSystemMarker(id: "repair:\(cell.x):\(cell.y)", cell: cell, color: .init(red: 0.4, green: 0.65, blue: 1, alpha: 1), symbol: "R", label: "REPAIR")
        }
        entityLayer.addChild(player)
        decoy.alpha = 0.45; decoy.isHidden = true; entityLayer.addChild(decoy)
        for _ in 0..<4 {
            let ring = SKShapeNode(); ring.fillColor = .clear; ring.lineWidth = 1.2
            ring.strokeColor = .init(red: 0.96, green: 0.77, blue: 0.42, alpha: 1)
            ring.isHidden = true; ring.zPosition = 3; world.addChild(ring); noiseRings.append(ring)
        }
        for _ in 0..<3 {
            let trail = SKShapeNode(); trail.fillColor = .init(red: 0.3, green: 0.85, blue: 0.8, alpha: 1)
            trail.strokeColor = .clear; trail.isHidden = true; trail.zPosition = 3
            world.addChild(trail); dashTrail.append(trail)
        }
        for definition in map.sentinels {
            let character = CharacterNode(guardCharacter: true)
            entityLayer.addChild(character); guards[definition.id] = character
            let cone = SKShapeNode(); cone.strokeColor = .clear; cones.addChild(cone); vision[definition.id] = cone
            let label = ProceduralArt.label("", size: 10, color: .init(red: 0.96, green: 0.77, blue: 0.42, alpha: 1))
            label.zPosition = 1; entityLayer.addChild(label); guardLabels[definition.id] = label
        }
    }

    private func addSystemMarker(id: String, cell: Cell, color: UIColor, symbol: String, label: String) {
        let marker = SKNode()
        let ring = SKShapeNode(circleOfRadius: 0.38)
        ring.fillColor = color.withAlphaComponent(0.12); ring.strokeColor = color.withAlphaComponent(0.85); ring.lineWidth = 0.035
        marker.addChild(ring)
        let glyph = ProceduralArt.label(symbol, size: 0.40, color: color); marker.addChild(glyph)
        let caption = ProceduralArt.label(label, size: 0.15, color: color.withAlphaComponent(0.85)); caption.position.y = -0.57; marker.addChild(caption)
        ProceduralArt.bake(marker); entityLayer.addChild(marker); systemMarkers[id] = (marker, cell)
    }

    override func update(_ currentTime: TimeInterval) {
        session?.frame(at: currentTime)
        guard let state = session?.state else { return }
        if state.tick != lastTick || session?.renderEveryFrame == true { render(state); lastTick = state.tick }
        let elapsed = previousFrame.map { max(0, min(0.1, currentTime - $0)) } ?? 1.0 / 60
        previousFrame = currentTime
        updateCamera(player: state.player, elapsed: elapsed)
    }

    private func updateCamera(player: Vector2, elapsed: Double) {
        guard !preview else { return }
        let halfWidth = size.width / 2
        let halfHeight = size.height / 2
        let target = CGPoint(
            // Keep the actor clear of the left joystick and the wider right action cluster at map edges.
            x: max(halfWidth - 112, min(CGFloat(player.x) * tile, CGFloat(content.map.width) * tile - halfWidth + 200)),
            y: -max(halfHeight - 24, min(CGFloat(player.y) * tile, CGFloat(content.map.height) * tile - halfHeight + 24))
        )
        let jump = hypot(followCamera.position.x - target.x, followCamera.position.y - target.y) > tile * 5
        let blend: CGFloat = !cameraReady || reducedMotion || jump ? 1 : 1 - exp(-CGFloat(elapsed) * 10)
        followCamera.position.x += (target.x - followCamera.position.x) * blend
        followCamera.position.y += (target.y - followCamera.position.y) * blend
        cameraReady = true
    }

    private func render(_ state: GameState) {
        renderTeammates()
        let blackout = MissionSystems.activeKind(state: state, content: content) == .blackout
        floorLayer.alpha = blackout ? 0.42 : 1; wallLayer.alpha = blackout ? 0.62 : 1; lightingLayer.alpha = blackout ? 0.06 : 1
        for task in content.map.mechanics?.tasks ?? [] { systemMarkers["task:" + task.id]?.node.alpha = state.world.puzzles[task.id]?.completed == true ? 0.25 : 1 }
        let repairCell = MissionSystems.repairTask(state: state, content: content)?.cell
        for (key, marker) in systemMarkers where key.hasPrefix("repair:") { marker.node.alpha = marker.cell == repairCell ? 1 : 0.28 }
        let moving = state.player.distance(to: previousPlayer) > 0.0001
        player.isHidden = session?.hideLocalPlayer == true
        player.render(position: state.player, facing: state.playerFacing, tile: tile, tick: state.tick, moving: moving, reducedMotion: reducedMotion)
        player.alpha = state.invulnerableTicks > 0 ? 0.55 : 1
        previousPlayer = state.player
        decoy.isHidden = state.decoy == nil
        if let hologram = state.decoy {
            decoy.render(position: hologram.position, facing: hologram.facing, tile: tile, tick: state.tick, moving: true, reducedMotion: reducedMotion)
        }
        if state.movement == .dashing { recentPositions.insert(state.player, at: 0); recentPositions = Array(recentPositions.prefix(4)) }
        else { recentPositions.removeAll(keepingCapacity: true) }
        for (index, trail) in dashTrail.enumerated() {
            trail.isHidden = reducedMotion || recentPositions.count <= index + 1
            if !trail.isHidden {
                trail.position = point(recentPositions[index + 1])
                trail.path = CGPath(ellipseIn: CGRect(x: -tile * 0.2, y: -tile * 0.2, width: tile * 0.4, height: tile * 0.4), transform: nil)
                trail.alpha = 0.28 - Double(index) * 0.07
            }
        }
        for (index, ring) in noiseRings.enumerated() {
            ring.isHidden = index >= state.noises.count
            if !ring.isHidden {
                let noise = state.noises[index]
                let age = Double(state.tick - noise.tick) / 25
                let radius = CGFloat(noise.radius) * tile * (reducedMotion ? 0.8 : 0.3 + age * 0.7)
                ring.position = point(noise.position)
                ring.path = CGPath(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2), transform: nil)
                ring.alpha = (1 - age) * 0.16
            }
        }
        for guardState in state.sentinels {
            guards[guardState.id]?.render(position: guardState.position, facing: guardState.facing, tile: tile, tick: state.tick, moving: previousGuardPositions[guardState.id] != guardState.position, reducedMotion: reducedMotion)
            guards[guardState.id]?.alpha = guardState.disabledTicks > 0 ? 0.5 : 1
            guards[guardState.id]?.zRotation = guardState.disabledTicks > 0 ? .pi / 2 : 0
            previousGuardPositions[guardState.id] = guardState.position
            if let cone = vision[guardState.id] { updateCone(cone, guardState: guardState, range: content.configuration.visionRange * (blackout ? 0.6 : 1)) }
            if let label = guardLabels[guardState.id] {
                switch guardState.mode {
                case .patrol, .returning: label.text = ""
                case .suspicious: label.text = "?"
                case .investigate: label.text = "CHECK ?"
                case .chase: label.text = "CHASE !"
                case .search: label.text = "SEARCH ?"
                case .disabled: label.text = "REST \((guardState.disabledTicks + 29) / 30)s"
                }
                label.position = point(guardState.position + Vector2(0, -0.65))
                label.fontColor = guardState.mode == .chase ? .init(red: 0.96, green: 0.43, blue: 0.46, alpha: 1) : .init(red: 0.96, green: 0.77, blue: 0.42, alpha: 1)
            }
        }
        for (id, node) in relics { node.isHidden = state.collected.contains(id) }
        let canExtract = MissionSystems.canExtract(state: state, content: content)
        exitNode.alpha = canExtract ? 1 : 0.5
        (exitNode.childNode(withName: "exitSymbol") as? SKLabelNode)?.text = MissionSystems.activeKind(state: state, content: content) == .exitSeal ? "×" : "↗"
    }

    private func renderTeammates() {
        let teammates = session?.teammates ?? []
        let ids = Set(teammates.map(\.id))
        for id in Array(teammateNodes.keys) where !ids.contains(id) {
            teammateNodes.removeValue(forKey: id)?.removeFromParent()
            teammateLabels.removeValue(forKey: id)?.removeFromParent()
            teammateDecoys.removeValue(forKey: id)?.removeFromParent()
        }
        for teammate in teammates {
            if teammateNodes[teammate.id] == nil {
                let node = CharacterNode(guardCharacter: false, operative: teammate.operative)
                entityLayer.addChild(node); teammateNodes[teammate.id] = node
                let label = ProceduralArt.label(teammate.name, size: 10, color: .white)
                entityLayer.addChild(label); teammateLabels[teammate.id] = label
                let ghost = CharacterNode(guardCharacter: false, operative: .echo)
                ghost.alpha = 0.4; entityLayer.addChild(ghost); teammateDecoys[teammate.id] = ghost
            }
            teammateNodes[teammate.id]?.render(position: teammate.state.player, facing: teammate.state.playerFacing, tile: tile, tick: teammate.state.tick, moving: teammate.state.movement != .still, reducedMotion: reducedMotion)
            teammateNodes[teammate.id]?.alpha = teammate.state.outcome == .captured ? 0.25 : teammate.state.invulnerableTicks > 0 ? 0.55 : 1
            teammateLabels[teammate.id]?.text = teammate.name + (teammate.state.outcome == .captured ? " · OUT" : "")
            teammateLabels[teammate.id]?.position = point(teammate.state.player + Vector2(0, -0.65))
            teammateDecoys[teammate.id]?.isHidden = teammate.state.decoy == nil
            if let ghost = teammate.state.decoy { teammateDecoys[teammate.id]?.render(position: ghost.position, facing: ghost.facing, tile: tile, tick: teammate.state.tick, moving: true, reducedMotion: reducedMotion) }
        }
    }

    private func updateCone(_ cone: SKShapeNode, guardState: SentinelState, range: Double) {
        cone.isHidden = guardState.disabledTicks > 0
        guard !cone.isHidden else { return }
        let path = CGMutablePath()
        let origin = point(guardState.position)
        path.move(to: origin)
        let angle = atan2(guardState.facing.y, guardState.facing.x)
        let half = content.configuration.visionDegrees * .pi / 360
        for i in 0...44 {
            let rayAngle = angle - half + Double(i) / 44 * half * 2
            let direction = Vector2(cos(rayAngle), sin(rayAngle))
            var distance = 0.0
            while distance < range {
                let candidate = guardState.position + direction * (distance + 0.06)
                if !content.map.isFloor(candidate.cell) { break }
                distance += 0.06
            }
            path.addLine(to: point(guardState.position + direction * distance))
        }
        path.closeSubpath(); cone.path = path
        cone.fillColor = guardState.mode == .chase || guardState.exposure > 0 ? .init(red: 0.95, green: 0.3, blue: 0.3, alpha: 0.30) : .init(red: 0.95, green: 0.78, blue: 0.4, alpha: guardState.mode == .patrol || guardState.mode == .returning ? 0.16 : 0.24)
    }
}
