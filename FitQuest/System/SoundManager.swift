import AVFoundation

/// The System's voice. Short tones are synthesized at runtime (no audio files,
/// no copyrighted samples) into a Solo Leveling-style set of UI blips and chimes.
enum SysSound {
    case tap, complete, uncomplete, notify, levelUp, confirm, openMenu, closeMenu, tabSwitch
}

final class SoundManager {
    static let shared = SoundManager()

    var enabled = true

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let sampleRate: Double = 44_100
    private let format: AVAudioFormat
    private var cache: [String: AVAudioPCMBuffer] = [:]
    private var filePlayers: [String: AVAudioPlayer] = [:]
    private var sessionReady = false
    private var started = false

    /// Audio file extensions checked for a custom sound (first match wins).
    private let fileExtensions = ["wav", "caf", "m4a", "mp3", "aif", "aiff"]

    /// One sine component with optional linear pitch glide and an amplitude.
    private struct Partial { var f0: Double; var f1: Double; var start: Double; var dur: Double; var amp: Double }

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    /// Configure the shared audio session once (respects the silent switch via
    /// `.ambient`, mixes with the user's music).
    private func ensureSession() {
        guard !sessionReady, enabled else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, options: [.mixWithOthers])
            try session.setActive(true)
            sessionReady = true
        } catch {
            enabled = false
        }
    }

    /// Lazily start the synth engine (only needed for generated tones).
    func start() {
        guard !started, enabled else { return }
        ensureSession()
        guard sessionReady else { return }
        do {
            try engine.start()
            player.play()
            started = true
        } catch {
            enabled = false
        }
    }

    func play(_ sound: SysSound) {
        guard enabled else { return }
        ensureSession()

        // Prefer a custom bundled audio file named after the sound case.
        if let player = filePlayer(for: sound) {
            player.currentTime = 0
            player.play()
            return
        }

        // Otherwise synthesize the tone.
        if !started { start() }
        guard started else { return }
        let key = "\(sound)"
        let buffer: AVAudioPCMBuffer
        if let cached = cache[key] {
            buffer = cached
        } else {
            buffer = render(partials(for: sound))
            cache[key] = buffer
        }
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    /// Returns a cached `AVAudioPlayer` for a custom file in `Sounds/` if one
    /// exists in the app bundle (e.g. `tap.wav`); otherwise nil → use synthesis.
    private func filePlayer(for sound: SysSound) -> AVAudioPlayer? {
        let key = "\(sound)"
        if let existing = filePlayers[key] { return existing }
        for ext in fileExtensions {
            if let url = Bundle.main.url(forResource: key, withExtension: ext),
               let p = try? AVAudioPlayer(contentsOf: url) {
                p.prepareToPlay()
                filePlayers[key] = p
                return p
            }
        }
        return nil
    }

    // MARK: - Synthesis

    private func render(_ partials: [Partial]) -> AVAudioPCMBuffer {
        let total = (partials.map { $0.start + $0.dur }.max() ?? 0.1) + 0.02
        let frames = AVAudioFrameCount(total * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let data = buffer.floatChannelData![0]
        for i in 0..<Int(frames) { data[i] = 0 }

        for p in partials {
            let startIdx = Int(p.start * sampleRate)
            let durIdx = max(1, Int(p.dur * sampleRate))
            var phase = 0.0
            for n in 0..<durIdx {
                let i = startIdx + n
                if i >= Int(frames) { break }
                let frac = Double(n) / Double(durIdx)
                let freq = p.f0 + (p.f1 - p.f0) * frac
                phase += 2.0 * Double.pi * freq / sampleRate
                data[i] += Float(sin(phase) * envelope(frac) * p.amp)
            }
        }
        // soft clip
        for i in 0..<Int(frames) { data[i] = max(-1, min(1, data[i])) }
        return buffer
    }

    /// Quick attack, gentle release — keeps tones click-free and "digital."
    private func envelope(_ frac: Double) -> Double {
        let attack = 0.06, release = 0.35
        let a = frac < attack ? frac / attack : 1.0
        let r = frac > (1 - release) ? (1 - frac) / release : 1.0
        return a * r
    }

    private func partials(for s: SysSound) -> [Partial] {
        switch s {
        case .tap:
            return [Partial(f0: 1180, f1: 1180, start: 0, dur: 0.05, amp: 0.22),
                    Partial(f0: 2360, f1: 2360, start: 0, dur: 0.03, amp: 0.06)]
        case .complete:
            return [Partial(f0: 880, f1: 1320, start: 0, dur: 0.13, amp: 0.22),
                    Partial(f0: 1760, f1: 1760, start: 0.07, dur: 0.10, amp: 0.10)]
        case .uncomplete:
            return [Partial(f0: 900, f1: 520, start: 0, dur: 0.12, amp: 0.18)]
        case .notify:
            return [Partial(f0: 660, f1: 660, start: 0, dur: 0.5, amp: 0.16),
                    Partial(f0: 990, f1: 990, start: 0.03, dur: 0.5, amp: 0.11)]
        case .levelUp:
            return [Partial(f0: 523, f1: 523, start: 0.00, dur: 0.20, amp: 0.18),
                    Partial(f0: 659, f1: 659, start: 0.10, dur: 0.22, amp: 0.18),
                    Partial(f0: 784, f1: 784, start: 0.20, dur: 0.26, amp: 0.18),
                    Partial(f0: 1046, f1: 1046, start: 0.30, dur: 0.55, amp: 0.20)]
        case .confirm:
            return [Partial(f0: 784, f1: 784, start: 0, dur: 0.10, amp: 0.18),
                    Partial(f0: 1175, f1: 1175, start: 0.07, dur: 0.16, amp: 0.18)]
        case .openMenu:
            return [Partial(f0: 520, f1: 1100, start: 0, dur: 0.16, amp: 0.16)]
        case .closeMenu:
            return [Partial(f0: 1100, f1: 520, start: 0, dur: 0.16, amp: 0.16)]
        case .tabSwitch:
            return [Partial(f0: 1000, f1: 1000, start: 0, dur: 0.05, amp: 0.16)]
        }
    }
}
