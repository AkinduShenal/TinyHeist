import SwiftUI
import CoreHaptics

private struct SavedPreferences: Codable {
    var reducedMotion = false
    var haptics = true
    var bestScore = 0
    var bestStars = 0
    var missionRecords: [String: MissionRecord]?
    var effectsVolume: Double?
    var ambienceVolume: Double?
    var selectedOperativeID: String?
}

@MainActor
final class Preferences: ObservableObject {
    @Published var reducedMotion: Bool { didSet { save() } }
    @Published var haptics: Bool { didSet { save() } }
    @Published private(set) var bestScore: Int { didSet { save() } }
    @Published private(set) var bestStars: Int { didSet { save() } }
    @Published private(set) var progress: CampaignProgress { didSet { save() } }
    @Published var effectsVolume: Double { didSet { save() } }
    @Published var ambienceVolume: Double { didSet { save() } }
    @Published private(set) var selectedOperative: Operative
    private var engine: CHHapticEngine?
    private let defaults: UserDefaults
    private let key = "tinyheist.preferences.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(SavedPreferences.self, from: $0) } ?? SavedPreferences()
        reducedMotion = saved.reducedMotion; haptics = saved.haptics
        bestScore = max(0, saved.bestScore); bestStars = min(3, max(0, saved.bestStars))
        effectsVolume = max(0, min(1, saved.effectsVolume ?? 0.7))
        ambienceVolume = max(0, min(1, saved.ambienceVolume ?? 0.18))
        // M1 stored only completed runs, so a legacy best is evidence the museum was won.
        // Honor that completion rather than forcing existing players to replay to unlock level 2.
        var records = saved.missionRecords ?? [:]
        if saved.missionRecords == nil && saved.bestScore > 0 && saved.bestStars > 0 {
            records["gallery_01"] = MissionRecord(score: max(0, saved.bestScore), stars: min(3, max(0, saved.bestStars)))
        }
        let restoredProgress = CampaignProgress(records: records)
        progress = restoredProgress
        let requested = saved.selectedOperativeID.flatMap(Operative.init(rawValue:)) ?? .shade
        selectedOperative = requested.isUnlocked(in: restoredProgress) ? requested : .shade
        if saved.missionRecords == nil || saved.effectsVolume == nil || saved.selectedOperativeID != selectedOperative.rawValue { save() }
    }

    private func save() {
        let saved = SavedPreferences(reducedMotion: reducedMotion, haptics: haptics, bestScore: bestScore, bestStars: bestStars, missionRecords: progress.records, effectsVolume: effectsVolume, ambienceVolume: ambienceVolume, selectedOperativeID: selectedOperative.rawValue)
        if let data = try? JSONEncoder().encode(saved) { defaults.set(data, forKey: key) }
    }

    func record(_ state: GameState, missionID: String) {
        guard state.outcome == .escaped else { return }
        bestScore = max(bestScore, state.score)
        bestStars = max(bestStars, state.stars)
        progress.record(state, missionID: missionID)
    }

    func select(_ operative: Operative) {
        guard operative.isUnlocked(in: progress) else { return }
        selectedOperative = operative; save()
    }

    func feedback(_ event: GameEvent) {
        switch event {
        case .capture, .escaped, .relicCollected, .dashStarted, .guardAlert, .guardDown, .decoyDeployed: break
        default: return
        }
        guard haptics, CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            if engine == nil { engine = try CHHapticEngine() }
            try engine?.start()
            let intensity: Float = event == .capture ? 0.8 : 0.35
            let pulse = CHHapticEvent(eventType: .hapticTransient, parameters: [
                .init(parameterID: .hapticIntensity, value: intensity),
                .init(parameterID: .hapticSharpness, value: 0.55)
            ], relativeTime: 0)
            let pattern = try CHHapticPattern(events: [pulse], parameters: [])
            try engine?.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        } catch { engine = nil }
    }
}
