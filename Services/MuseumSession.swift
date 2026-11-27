import Foundation
import Combine

struct MuseumTeammate {
    var id: String
    var name: String
    var operative: Operative
    var state: GameState
}
@MainActor
protocol MuseumSession: AnyObject {
    var state: GameState { get }
    var renderEveryFrame: Bool { get }
    var hideLocalPlayer: Bool { get }
    var teammates: [MuseumTeammate] { get }
    func frame(at time: TimeInterval)
}
extension GameSession: MuseumSession {
    var renderEveryFrame: Bool { false }
    var hideLocalPlayer: Bool { false }
    var teammates: [MuseumTeammate] { [] }
}

@MainActor
protocol PuzzleSession: ObservableObject {
    var puzzleProgress: PuzzleProgress { get }
    func puzzleChoice(_ value: Int)
    func closePuzzle()
    func puzzlePause()
}
extension GameSession: PuzzleSession {
    func puzzlePause() { pause() }
}
extension OnlineSession: PuzzleSession {
    func puzzlePause() { closePuzzle(); menuVisible = true }
}
