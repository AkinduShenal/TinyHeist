import Foundation

public enum Collision {
    public static func canOccupy(_ point: Vector2, radius: Double, map: MuseumMap) -> Bool {
        guard point.x.isFinite, point.y.isFinite, radius > 0 else { return false }
        for y in Int(floor(point.y - radius))...Int(floor(point.y + radius)) {
            for x in Int(floor(point.x - radius))...Int(floor(point.x + radius)) where !map.isFloor(Cell(x: x, y: y)) {
                let nearestX = max(Double(x), min(point.x, Double(x + 1)))
                let nearestY = max(Double(y), min(point.y, Double(y + 1)))
                if hypot(point.x - nearestX, point.y - nearestY) < radius - 0.000001 { return false }
            }
        }
        return true
    }

    public static func move(from position: Vector2, by delta: Vector2, radius: Double, map: MuseumMap) -> Vector2 {
        // Subdivide even future high-speed movement so it cannot tunnel through a wall.
        let steps = max(1, Int(ceil(delta.length / (radius * 0.5))))
        let step = delta * (1 / Double(steps))
        var result = position
        for _ in 0..<steps {
            let x = Vector2(result.x + step.x, result.y)
            if canOccupy(x, radius: radius, map: map) { result = x }
            let y = Vector2(result.x, result.y + step.y)
            if canOccupy(y, radius: radius, map: map) { result = y }
        }
        return result
    }
}

public enum Visibility {
    public static func hasLineOfSight(from a: Vector2, to b: Vector2, map: MuseumMap) -> Bool {
        // Fine grid ray sampling is bounded by the tiny map and catches corner occlusion.
        let count = max(1, Int(ceil(a.distance(to: b) / 0.04)))
        for i in 0...count where !map.isFloor((a + (b - a) * (Double(i) / Double(count))).cell) { return false }
        return true
    }
    public static func canSee(from origin: Vector2, facing: Vector2, target: Vector2, range: Double, degrees: Double, map: MuseumMap) -> Bool {
        let offset = target - origin
        guard offset.length <= range else { return false }
        if offset.length < 0.35 { return hasLineOfSight(from: origin, to: target, map: map) }
        let dot = facing.normalized.x * offset.normalized.x + facing.normalized.y * offset.normalized.y
        return dot >= cos(degrees * .pi / 360) && hasLineOfSight(from: origin, to: target, map: map)
    }
}
