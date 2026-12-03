import AVFoundation
import CoreHaptics
import UIKit

/// Flashlight (LED torch) control. Availability depends on the device (most iPads have
/// no torch) and on iOS state (e.g. the camera being used by another app, thermal limits).
@MainActor
final class TorchController {
    private var device: AVCaptureDevice?
    private var locked = false

    static var isAvailable: Bool {
        guard let d = AVCaptureDevice.default(for: .video) else { return false }
        return d.hasTorch
    }

    func begin() -> Bool {
        guard let d = AVCaptureDevice.default(for: .video), d.hasTorch, d.isTorchAvailable else { return false }
        do {
            try d.lockForConfiguration()
            device = d
            locked = true
            return true
        } catch {
            return false
        }
    }

    func set(_ on: Bool, level: Double) {
        guard locked, let d = device else { return }
        if on {
            let l = Float(max(0.05, min(level, 1.0)))
            try? d.setTorchModeOn(level: min(l, AVCaptureDevice.maxAvailableTorchLevel))
        } else if d.torchMode != .off {
            d.torchMode = .off
        }
    }

    func end() {
        guard let d = device else { return }
        if locked {
            if d.torchMode != .off { d.torchMode = .off }
            d.unlockForConfiguration()
        }
        locked = false
        device = nil
    }
}

/// Vibration output using Core Haptics continuous events.
@MainActor
final class VibrationController {
    private var engine: CHHapticEngine?

    static var isAvailable: Bool { CHHapticEngine.capabilitiesForHardware().supportsHaptics }

    func begin() {
        guard VibrationController.isAvailable else { return }
        if engine == nil { engine = try? CHHapticEngine() }
        engine?.isAutoShutdownEnabled = false
        try? engine?.start()
    }

    func pulse(duration: TimeInterval) {
        guard let engine else { return }
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
            ],
            relativeTime: 0,
            duration: duration
        )
        if let pattern = try? CHHapticPattern(events: [event], parameters: []),
           let player = try? engine.makePlayer(with: pattern) {
            try? player.start(atTime: CHHapticTimeImmediate)
        }
    }

    func end() {
        engine?.stop(completionHandler: nil)
    }
}

/// Plays a Morse message through any combination of sound, flashlight, screen and vibration.
/// All outputs follow the same `MorseTimeline`; sound is sample-accurate, the other outputs
/// are driven by a drift-free clock loop that sleeps until each segment's absolute deadline.
@MainActor
final class MorseTransmitter: ObservableObject {

    enum State: Equatable { case idle, playing, paused }

    struct Channels: Equatable {
        var sound = true
        var torch = false
        var screen = false
        var vibration = false
        var isEmpty: Bool { !sound && !torch && !screen && !vibration }
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var signalOn = false
    @Published private(set) var currentLetterIndex: Int?
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var timeline = MorseTimeline()
    @Published private(set) var morse = ""
    @Published var torchWarning: String?

    var progress: Double {
        timeline.totalDuration > 0 ? min(1, elapsed / timeline.totalDuration) : 0
    }

    private let tone = ToneEngine()
    private let torch = TorchController()
    private let vibration = VibrationController()
    private var loopTask: Task<Void, Never>?
    private var channels = Channels()
    private var frequency: Double = 650
    private var volume: Double = 0.8
    private var torchLevel: Double = 1
    private var repeats = false
    private var torchActive = false
    private var loopBase: ContinuousClock.Instant?

    /// Starts transmitting. Any previous transmission is stopped first (no overlap).
    func play(morse: String, timing: MorseTiming, channels: Channels, frequency: Double,
              volume: Double, torchLevel: Double, repeats: Bool = false) {
        stop()
        let tl = MorseTimeline.build(morse: morse, timing: timing)
        guard !tl.isEmpty, !channels.isEmpty else { return }
        self.morse = MorseEngine.canonicalMorse(morse)
        self.timeline = tl
        self.channels = channels
        self.frequency = frequency
        self.volume = volume
        self.torchLevel = torchLevel
        self.repeats = repeats
        startOutputs(from: 0)
    }

    /// Plays a single short preview (used by the learning screens). Sound only.
    func preview(code: String, timing: MorseTiming, frequency: Double, volume: Double) {
        play(morse: code, timing: timing, channels: Channels(sound: true), frequency: frequency,
             volume: volume, torchLevel: 1)
    }

    func pause() {
        guard state == .playing else { return }
        if let base = loopBase {
            let d = ContinuousClock().now - base
            let seconds = Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
            elapsed = max(0, min(seconds, timeline.totalDuration))
        }
        loopTask?.cancel()
        loopTask = nil
        if channels.sound { tone.pause() }
        setSignal(false)
        state = .paused
    }

    func resume() {
        guard state == .paused else { return }
        startOutputs(from: elapsed)
    }

    func togglePause() {
        if state == .playing { pause() } else if state == .paused { resume() }
    }

    func stop() {
        loopTask?.cancel()
        loopTask = nil
        tone.stop()
        setSignal(false)
        if torchActive {
            torch.end()
            torchActive = false
        }
        vibration.end()
        state = .idle
        elapsed = 0
        currentLetterIndex = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func startOutputs(from offset: TimeInterval) {
        torchWarning = nil
        if channels.torch && !torchActive {
            torchActive = torch.begin()
            if !torchActive {
                torchWarning = L("الفلاش غير متاح الآن على هذا الجهاز.", "The flashlight is not available right now on this device.")
            }
        }
        if channels.vibration { vibration.begin() }
        if channels.sound {
            if offset == 0 {
                tone.start(timeline: timeline, frequency: frequency, volume: volume, offset: 0)
            } else {
                tone.resume()
            }
        }
        UIApplication.shared.isIdleTimerDisabled = true
        state = .playing
        let tl = timeline
        loopTask = Task { [weak self] in
            await self?.runLoop(timeline: tl, offset: offset)
        }
    }

    private func runLoop(timeline tl: MorseTimeline, offset: TimeInterval) async {
        let clock = ContinuousClock()
        let base = clock.now - .milliseconds(Int64(offset * 1000))
        loopBase = base
        let starts = tl.startTimes
        for (i, seg) in tl.segments.enumerated() {
            let segStart = starts[i]
            let segEnd = segStart + seg.duration
            if segEnd <= offset { continue }
            let deadline = base + .milliseconds(Int64(max(segStart, offset) * 1000))
            do { try await clock.sleep(until: deadline, tolerance: .milliseconds(1)) } catch { return }
            if Task.isCancelled { return }
            elapsed = max(segStart, offset)
            currentLetterIndex = seg.letterIndex
            setSignal(seg.isOn)
            if seg.isOn && channels.vibration {
                vibration.pulse(duration: segEnd - max(segStart, offset))
            }
        }
        let endDeadline = base + .milliseconds(Int64(tl.totalDuration * 1000))
        do { try await clock.sleep(until: endDeadline, tolerance: .milliseconds(1)) } catch { return }
        if Task.isCancelled { return }
        setSignal(false)
        elapsed = tl.totalDuration
        if repeats {
            // Word gap before repeating.
            let gap = tl.totalDuration > 0 ? 1.0 : 0
            do { try await Task.sleep(nanoseconds: UInt64(gap * 1_000_000_000)) } catch { return }
            if Task.isCancelled { return }
            elapsed = 0
            if channels.sound {
                tone.start(timeline: tl, frequency: frequency, volume: volume, offset: 0)
            }
            loopTask = Task { [weak self] in
                await self?.runLoop(timeline: tl, offset: 0)
            }
            return
        }
        finish()
    }

    private func finish() {
        loopTask = nil
        tone.stop()
        if torchActive {
            torch.end()
            torchActive = false
        }
        vibration.end()
        state = .idle
        currentLetterIndex = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func setSignal(_ on: Bool) {
        if signalOn != on { signalOn = on }
        if channels.torch && torchActive { torch.set(on, level: torchLevel) }
    }
}
