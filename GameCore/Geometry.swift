import Foundation

public struct Vector2: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(_ x: Double = 0, _ y: Double = 0) { self.x = x; self.y = y }
    public static let zero = Vector2()
    public var length: Double { hypot(x, y) }
    public var normalized: Vector2 { length > 0.00001 ? self * (1 / length) : .zero }
    public var bounded: Vector2 { x.isFinite && y.isFinite ? (length > 1 ? normalized : self) : .zero }
    public static func + (a: Self, b: Self) -> Self { .init(a.x + b.x, a.y + b.y) }
    public static func - (a: Self, b: Self) -> Self { .init(a.x - b.x, a.y - b.y) }
    public static func * (a: Self, b: Double) -> Self { .init(a.x * b, a.y * b) }
    public func distance(to other: Self) -> Double { (self - other).length }
    public var cell: Cell { Cell(x: Int(floor(x)), y: Int(floor(y))) }
}

public struct Cell: Codable, Hashable, Sendable {
    public var x: Int
    public var y: Int
    public init(x: Int, y: Int) { self.x = x; self.y = y }
    public var center: Vector2 { Vector2(Double(x) + 0.5, Double(y) + 0.5) }
    public var neighbors: [Cell] {
        [.init(x: x + 1, y: y), .init(x: x - 1, y: y), .init(x: x, y: y + 1), .init(x: x, y: y - 1)]
    }
}

/// Platform-independent reproducible randomness for procedural art and later match variations.
public struct SeededRandom: Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    public mutating func unit() -> Double { Double(next() >> 11) / Double(UInt64(1) << 53) }
}
