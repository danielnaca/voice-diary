//
//  TranscriptionService.swift
//  Voice diary
//
//  Core responsibility: Loads the on-device ASR model and runs record/transcribe.

@preconcurrency import FluidAudio
import AVFoundation
import Foundation
import os.log

private let logger = Logger(subsystem: "com.voicediary", category: "transcription")

// MARK: - Public state types

enum LoadPhase: Equatable {
    case listing
    case downloading
    case compiling

    var label: String {
        switch self {
        case .listing: return "Preparing…"
        case .downloading: return "Downloading speech model…"
        case .compiling: return "Optimizing for your device…"
        }
    }
}

enum ModelReadiness: Equatable {
    case notStarted
    case loading(fraction: Double, phase: LoadPhase)
    case ready
    case failed(message: String)
}

enum RecordingState: Equatable {
    case idle
    case recording
    case transcribing
}

enum TranscriptionError: LocalizedError {
    case modelNotReady
    case audioTooShort
    case modelLoadFailed(Error)
    case recordingFailed(Error)
    case transcriptionFailed(Error)

    var errorDescription: String? {
        switch self {
        case .modelNotReady:
            return "Speech model is still loading."
        case .audioTooShort:
            return "Recording was too short — please record at least 1 second."
        case .modelLoadFailed(let error):
            return "Failed to load the speech model: \(error.localizedDescription)"
        case .recordingFailed(let error):
            return "Could not record audio: \(error.localizedDescription)"
        case .transcriptionFailed(let error):
            return "Could not transcribe the recording: \(error.localizedDescription)"
        }
    }

    var isRecoverable: Bool {
        switch self {
        case .modelNotReady, .modelLoadFailed, .recordingFailed, .transcriptionFailed:
            return true
        case .audioTooShort:
            return false
        }
    }
}

// MARK: - Service

@MainActor
@Observable
final class TranscriptionService {
    static let shared = TranscriptionService()

    private(set) var readiness: ModelReadiness = .notStarted
    private(set) var recordingState: RecordingState = .idle

    static let levelBarCount = 40

    private(set) var recentLevels: [Float] = Array(repeating: 0, count: TranscriptionService.levelBarCount)

    private let asrManager = AsrManager(config: .default)
    private var modelsLoaded = false
    private var audioEngine: AVAudioEngine?
    private var audioFile: AVAudioFile?
    private var recordingURL: URL?
    private var recordingStart: Date?

    private init() {}

    // MARK: Model loading

    func loadModel() async {
        if case .ready = readiness { return }
        if case .loading = readiness { return }

        readiness = .loading(fraction: 0, phase: .listing)

        do {
            let models = try await AsrModels.downloadAndLoad(
                version: .v3,
                encoderPrecision: .int8,
                progressHandler: { progress in
                    Task { @MainActor in
                        TranscriptionService.shared.applyProgress(progress)
                    }
                }
            )
            try await asrManager.loadModels(models)
            modelsLoaded = true
            readiness = .ready
            logger.info("Model ready")
        } catch {
            logger.error("Model load failed: \(error.localizedDescription)")
            readiness = .failed(message: error.localizedDescription)
        }
    }

    func retryLoad() async {
        readiness = .notStarted
        await loadModel()
    }

    private func applyProgress(_ progress: DownloadUtils.DownloadProgress) {
        let phase: LoadPhase
        switch progress.phase {
        case .listing: phase = .listing
        case .downloading: phase = .downloading
        case .compiling: phase = .compiling
        }
        // Don't regress past .ready (late callbacks after success).
        if case .ready = readiness { return }
        readiness = .loading(fraction: progress.fractionCompleted, phase: phase)
    }

    // MARK: Recording

    func startRecording() throws {
        guard case .ready = readiness else { throw TranscriptionError.modelNotReady }
        guard recordingState == .idle else { return }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.record, mode: .default)
            try session.setActive(true)
        } catch {
            throw TranscriptionError.recordingFailed(error)
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("rec-\(UUID().uuidString).caf")

        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)

        let file: AVAudioFile
        do {
            file = try AVAudioFile(forWriting: url, settings: format.settings)
        } catch {
            throw TranscriptionError.recordingFailed(error)
        }

        recentLevels = Array(repeating: 0, count: Self.levelBarCount)

        input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
            try? file.write(from: buffer)
            let level = Self.computeLevel(buffer: buffer)
            Task { @MainActor in
                TranscriptionService.shared.appendLevel(level)
            }
        }

        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw TranscriptionError.recordingFailed(error)
        }

        self.audioEngine = engine
        self.audioFile = file
        self.recordingURL = url
        self.recordingStart = Date()
        self.recordingState = .recording
    }

    func stopRecording() async throws -> Recording {
        guard recordingState == .recording, let url = recordingURL else {
            throw TranscriptionError.recordingFailed(
                NSError(domain: "voicediary", code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "No active recording"])
            )
        }

        let duration = Date().timeIntervalSince(recordingStart ?? .now)

        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine = nil
        audioFile = nil
        recordingURL = nil
        recordingStart = nil

        defer { try? FileManager.default.removeItem(at: url) }

        guard duration >= 1.0 else {
            recordingState = .idle
            throw TranscriptionError.audioTooShort
        }

        recordingState = .transcribing
        do {
            var decoderState = TdtDecoderState.make(decoderLayers: 2)
            let result = try await asrManager.transcribe(url, decoderState: &decoderState)
            let recording = Recording(text: result.text, timestamp: Date(), duration: duration)
            recordingState = .idle
            return recording
        } catch {
            recordingState = .idle
            throw TranscriptionError.transcriptionFailed(error)
        }
    }

    // MARK: Audio level metering

    private func appendLevel(_ level: Float) {
        recentLevels.removeFirst()
        recentLevels.append(level)
    }

    private static func computeLevel(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?.pointee else { return 0 }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<count {
            let sample = channelData[i]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(count))
        let db = 20 * log10(max(rms, 0.000001))
        // Map -60 dB → 0, 0 dB → 1.
        return max(0, min(1, (db + 60) / 60))
    }
}
