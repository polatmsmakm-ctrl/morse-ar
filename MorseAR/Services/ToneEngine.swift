import AVFoundation

/// Render state shared with the real-time audio thread.
/// It is only mutated from the main thread while the engine is stopped or paused.
final class ToneRenderState {
    var onFlags: [Bool] = []
    var segmentEnds: [Int64] = []
    var totalSamples: Int64 = 0
    var sampleIndex: Int64 = 0
    var segmentIndex = 0
    var phase: Double = 0
    var gain: Float = 0
    var amplitude: Float = 0.8
    var frequency: Double = 650
    var sampleRate: Double = 44_100
    var active = false
}

/// Sample-accurate Morse tone generator built on AVAudioEngine + AVAudioSourceNode.
/// The whole message is described by a `MorseTimeline`; samples are generated on the fly,
/// so long messages use almost no memory and never block the UI.
/// Each tone has a 4 ms raised envelope to avoid clicks.
@MainActor
final class ToneEngine {

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private let state = ToneRenderState()
    private var configured = false

    private func configureIfNeeded() {
        guard !configured else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)

        var sampleRate = session.sampleRate
        if sampleRate <= 0 { sampleRate = 44_100 }
        state.sampleRate = sampleRate
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }

        let node = ToneEngine.makeSourceNode(format: format, state: state)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        sourceNode = node
        configured = true
    }

    /// Built outside the main actor: the render block runs on the real-time audio thread.
    nonisolated private static func makeSourceNode(format: AVAudioFormat, state st: ToneRenderState) -> AVAudioSourceNode {
        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let rampStep = Float(1.0 / (st.sampleRate * 0.004))
            let phaseStep = 2.0 * Double.pi * st.frequency / st.sampleRate
            for frame in 0..<Int(frameCount) {
                var target: Float = 0
                if st.active && st.sampleIndex < st.totalSamples {
                    while st.segmentIndex < st.segmentEnds.count - 1 && st.sampleIndex >= st.segmentEnds[st.segmentIndex] {
                        st.segmentIndex += 1
                    }
                    if st.segmentIndex < st.onFlags.count && st.onFlags[st.segmentIndex] {
                        target = st.amplitude
                    }
                    st.sampleIndex += 1
                }
                if st.gain < target {
                    st.gain = min(target, st.gain + rampStep)
                } else if st.gain > target {
                    st.gain = max(target, st.gain - rampStep)
                }
                let value = Float(sin(st.phase)) * st.gain
                st.phase += phaseStep
                if st.phase > 2.0 * Double.pi { st.phase -= 2.0 * Double.pi }
                for buffer in buffers {
                    if let data = buffer.mData {
                        data.assumingMemoryBound(to: Float.self)[frame] = value
                    }
                }
            }
            return noErr
        }
    }

    /// Starts playing the timeline from `offset` seconds.
    func start(timeline: MorseTimeline, frequency: Double, volume: Double, offset: TimeInterval = 0) {
        configureIfNeeded()
        engine.pause()
        let sr = state.sampleRate
        var ends: [Int64] = []
        var flags: [Bool] = []
        var t: TimeInterval = 0
        for seg in timeline.segments {
            t += seg.duration
            ends.append(Int64((t * sr).rounded()))
            flags.append(seg.isOn)
        }
        state.onFlags = flags
        state.segmentEnds = ends
        state.totalSamples = ends.last ?? 0
        state.sampleIndex = Int64((offset * sr).rounded())
        state.segmentIndex = 0
        state.frequency = frequency
        state.amplitude = Float(max(0, min(1, volume)))
        state.active = true
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning { try engine.start() }
        } catch {
            state.active = false
        }
    }

    func pause() {
        engine.pause()
    }

    func resume() {
        try? engine.start()
    }

    func stop() {
        state.active = false
        engine.stop()
        state.gain = 0
        state.sampleIndex = 0
        state.segmentIndex = 0
    }
}
