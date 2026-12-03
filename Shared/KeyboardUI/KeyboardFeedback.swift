import AVFoundation
import UIKit

/// Haptic + Morse tone feedback for the keyboard.
/// Inside the keyboard extension iOS only allows haptics and audio when the user
/// enabled "Allow Full Access", so `allowed` is set accordingly by the model.
@MainActor
final class KeyboardFeedback {
    var hapticsEnabled = true
    var soundEnabled = false
    var allowed = true
    var configureSession = false

    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private var dotPlayer: AVAudioPlayer?
    private var dashPlayer: AVAudioPlayer?
    private var frequency: Double = 0
    private var sessionReady = false

    func prepare() {
        guard allowed, hapticsEnabled else { return }
        light.prepare()
    }

    func keyTap() {
        guard allowed, hapticsEnabled else { return }
        light.impactOccurred()
    }

    func strongTap() {
        guard allowed, hapticsEnabled else { return }
        medium.impactOccurred()
    }

    func error() {
        guard allowed, hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    func dot(frequency f: Double) { playTone(dash: false, frequency: f) }
    func dash(frequency f: Double) { playTone(dash: true, frequency: f) }

    private func playTone(dash: Bool, frequency f: Double) {
        guard allowed, soundEnabled else { return }
        if configureSession && !sessionReady {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            sessionReady = true
        }
        if f != frequency || dotPlayer == nil {
            frequency = f
            dotPlayer = try? AVAudioPlayer(data: KeyboardFeedback.toneWAV(frequency: f, duration: 0.07))
            dashPlayer = try? AVAudioPlayer(data: KeyboardFeedback.toneWAV(frequency: f, duration: 0.21))
            dotPlayer?.prepareToPlay()
            dashPlayer?.prepareToPlay()
        }
        let p = dash ? dashPlayer : dotPlayer
        p?.currentTime = 0
        p?.play()
    }

    /// 16-bit mono PCM WAV with a short attack/release envelope.
    nonisolated static func toneWAV(frequency: Double, duration: Double, sampleRate: Double = 22_050) -> Data {
        let count = Int(duration * sampleRate)
        let ramp = Int(0.005 * sampleRate)
        var samples = [Int16](repeating: 0, count: count)
        for i in 0..<count {
            var env = 1.0
            if i < ramp { env = Double(i) / Double(ramp) }
            if i > count - ramp { env = Double(count - i) / Double(ramp) }
            let v = sin(2 * Double.pi * frequency * Double(i) / sampleRate) * env * 0.6
            samples[i] = Int16(max(-1, min(1, v)) * Double(Int16.max))
        }
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
        }
        let byteCount = UInt32(count * 2)
        data.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36) + byteCount)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        append(UInt32(16))
        append(UInt16(1))            // PCM
        append(UInt16(1))            // mono
        append(UInt32(sampleRate))
        append(UInt32(sampleRate) * 2)
        append(UInt16(2))            // block align
        append(UInt16(16))           // bits
        data.append(contentsOf: Array("data".utf8))
        append(byteCount)
        for s in samples { append(s) }
        return data
    }
}
