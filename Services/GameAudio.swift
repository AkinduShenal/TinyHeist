import AVFoundation
import Combine
import Foundation

enum SoundCue: String, CaseIterable {
    case step, quietStep = "quiet_step", guardStep = "guard_step", dash, loot, alert, investigate, capture, escape, failure, takedown, hologram
}

/// Short prepared voices avoid file IO during play; the audio session mixes and respects Silent Mode.
@MainActor
final class GameAudio: ObservableObject {
    private var voices: [SoundCue: [AVAudioPlayer]] = [:]
    private var cursors: [SoundCue: Int] = [:]
    private var ambience: AVAudioPlayer?
    private var effectsVolume: Float = 0.7
    private var ambienceVolume: Float = 0.18
    private var active = false
    @Published private(set) var unavailable = false
    var loadedEffectCount: Int { voices.count }
    var hasAmbience: Bool { ambience != nil }
    var isAmbiencePlaying: Bool { ambience?.isPlaying ?? false }

    init(bundle: Bundle = .main) {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        for cue in SoundCue.allCases {
            guard let url = bundle.url(forResource: cue.rawValue, withExtension: "wav", subdirectory: "GameData/audio") else { unavailable = true; continue }
            let pool = (0..<3).compactMap { _ -> AVAudioPlayer? in
                guard let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
                player.prepareToPlay()
                return player
            }
            if pool.count == 3 { voices[cue] = pool } else { unavailable = true }
        }
        if let url = bundle.url(forResource: "ambience", withExtension: "wav", subdirectory: "GameData/audio"), let player = try? AVAudioPlayer(contentsOf: url) {
            player.numberOfLoops = -1; player.prepareToPlay(); ambience = player
        } else { unavailable = true }
    }

    func volumes(effects: Double, ambient: Double) {
        effectsVolume = Float(max(0, min(1, effects.isFinite ? effects : 0)))
        ambienceVolume = Float(max(0, min(1, ambient.isFinite ? ambient : 0)))
        ambience?.volume = ambienceVolume
        if active {
            if ambienceVolume > 0, ambience?.isPlaying == false { ambience?.play() }
            if ambienceVolume == 0 { ambience?.pause() }
        }
        if effectsVolume == 0 { voices.values.flatMap { $0 }.forEach { $0.stop() } }
    }

    func start() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            active = true
            unavailable = loadedEffectCount != SoundCue.allCases.count || !hasAmbience
            ambience?.volume = ambienceVolume
            if ambienceVolume > 0 { ambience?.play() }
        } catch { active = false; unavailable = true }
    }

    func pause() {
        active = false; ambience?.pause()
        voices.values.flatMap { $0 }.forEach { $0.stop() }
    }

    func stop() {
        pause(); ambience?.currentTime = 0
    }

    func endAmbience() { ambience?.stop() }

    func play(_ cue: SoundCue, gain: Float = 1, pan: Float = 0) {
        guard active, effectsVolume > 0, let pool = voices[cue], !pool.isEmpty else { return }
        let index = cursors[cue, default: 0] % pool.count
        let voice = pool[index]
        voice.stop(); voice.currentTime = 0
        voice.volume = effectsVolume * max(0, min(1, gain))
        voice.pan = max(-1, min(1, pan)); voice.play()
        cursors[cue] = (index + 1) % pool.count
    }

    func handle(_ event: GameEvent, listener: Vector2) {
        switch event {
        case .playerStep(let mode): play(mode == .sneaking ? .quietStep : .step, gain: mode == .dashing ? 0.8 : 0.55)
        case .guardStep(let position):
            let distance = position.distance(to: listener)
            if distance < 9 { play(.guardStep, gain: Float(1 - distance / 9) * 0.65, pan: Float((position.x - listener.x) / 6)) }
        case .dashStarted: play(.dash)
        case .guardAlert: play(.alert)
        case .guardInvestigating: play(.investigate, gain: 0.45)
        case .guardDown: play(.takedown, gain: 0.7)
        case .guardRecovered: play(.investigate, gain: 0.5)
        case .decoyDeployed: play(.hologram)
        case .decoyDispelled: play(.investigate, gain: 0.25)
        case .taskCompleted: play(.loot, gain: 0.6)
        case .passageUsed: play(.dash, gain: 0.5)
        case .sabotageStarted: play(.alert, gain: 0.55)
        case .sabotageEnded: play(.hologram, gain: 0.45)
        case .relicCollected: play(.loot)
        case .capture: play(.capture)
        case .escaped: ambience?.stop(); play(.escape)
        case .timedOut: ambience?.stop(); play(.failure)
        }
    }
}
