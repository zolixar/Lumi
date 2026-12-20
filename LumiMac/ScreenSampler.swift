import CoreMedia
import os
import ScreenCaptureKit

/// Captures a tiny copy of one display (and optionally system audio energy) and keeps only its current colour.
/// No picture or audio is ever stored or sent anywhere.
final class ScreenSampler: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    private struct State {
        var colour = LinearColour.black
        var audioEnergy = 0.0
        var isRunning = false
        var intensity = 0.0
        var zone = MovieSettingsPayload.SamplingZone.fullFrame
        var hasSeenFrame = false
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let queue = DispatchQueue(label: "\(LumiConfiguration.bundleID).screen", qos: .userInitiated)
    private var stream: SCStream?

    var colour: LinearColour { state.withLock { $0.colour } }
    var audioEnergy: Double { state.withLock { $0.audioEnergy } }
    var isRunning: Bool { state.withLock { $0.isRunning } }
    var hasSeenFrame: Bool { state.withLock { $0.hasSeenFrame } }

    /// How little white and grey areas count, 0...1.
    var intensity: Double {
        get { state.withLock { $0.intensity } }
        set { state.withLock { $0.intensity = newValue } }
    }

    var zone: MovieSettingsPayload.SamplingZone {
        get { state.withLock { $0.zone } }
        set { state.withLock { $0.zone = newValue } }
    }

    @MainActor func start(display id: CGDirectDisplayID, captureAudio: Bool = false) async throws {
        await stop()
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        guard let display = content.displays.first(where: { $0.displayID == id }) ?? content.displays.first else {
            throw CocoaError(.featureUnsupported)
        }
        // Leave Lumi's own panel out, or its glow would feed back into the colour.
        let own = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        let filter = SCContentFilter(display: display, excludingApplications: own, exceptingWindows: [])

        let configuration = SCStreamConfiguration()
        configuration.width = 96
        configuration.height = max(1, 96 * display.height / max(1, display.width))
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.colorSpaceName = CGColorSpace.sRGB
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 20)
        configuration.showsCursor = false
        configuration.capturesAudio = captureAudio
        if captureAudio {
            configuration.excludesCurrentProcessAudio = true
            configuration.channelCount = 1
            configuration.sampleRate = 48000
        }

        let stream = SCStream(filter: filter, configuration: configuration, delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        if captureAudio {
            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
        }
        try await stream.startCapture()
        self.stream = stream
        state.withLock { $0.isRunning = true }
    }

    @MainActor func stop() async {
        state.withLock { $0 = State(intensity: $0.intensity, zone: $0.zone) }
        guard let stream else { return }
        self.stream = nil
        try? await stream.stopCapture()
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        if type == .audio {
            updateAudioEnergy(from: sample)
            return
        }
        // Frames only carry pixels when something on screen changed.
        guard type == .screen, let buffer = sample.imageBuffer else { return }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return }
        let height = CVPixelBufferGetHeight(buffer), bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let (intensity, zone) = state.withLock { ($0.intensity, $0.zone) }
        let colour = PictureColour.colour(of: UnsafeRawBufferPointer(start: base, count: bytesPerRow * height),
                                          width: CVPixelBufferGetWidth(buffer), height: height, bytesPerRow: bytesPerRow,
                                          intensity: intensity, zone: zone)
        state.withLock {
            $0.colour = colour
            $0.hasSeenFrame = true
        }
    }

    private func updateAudioEnergy(from sample: CMSampleBuffer) {
        guard let blockBuffer = CMSampleBufferGetDataBuffer(sample) else { return }
        var length = 0
        var pointer: UnsafeMutablePointer<Int8>?
        guard CMBlockBufferGetDataPointer(blockBuffer, atOffset: 0, lengthAtOffsetOut: nil,
                                          totalLengthOut: &length, dataPointerOut: &pointer) == noErr,
              let pointer, length >= MemoryLayout<Float>.size else { return }
        let count = length / MemoryLayout<Float>.size
        let floats = UnsafeRawPointer(pointer).bindMemory(to: Float.self, capacity: count)
        var sumSquares = 0.0
        let strideStep = max(1, count / 256)
        var samples = 0
        for i in stride(from: 0, to: count, by: strideStep) {
            let v = Double(floats[i])
            if v.isFinite {
                sumSquares += v * v
                samples += 1
            }
        }
        guard samples > 0 else { return }
        let rms = sqrt(sumSquares / Double(samples))
        // Perceptually map RMS (~0.01...0.35) into a pleasant 0...1 energy envelope.
        let normalized = min(max(pow(rms * 3.4, 0.72), 0), 1)
        state.withLock { s in
            // Fast attack, smooth release to prevent harsh flicker.
            let alpha = normalized > s.audioEnergy ? 0.45 : 0.16
            s.audioEnergy = s.audioEnergy + (normalized - s.audioEnergy) * alpha
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        state.withLock { $0.isRunning = false }
    }
}
