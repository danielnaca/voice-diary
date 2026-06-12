//
//  TranscriptionService.swift
//  Voice diary
//
//  Core responsibility: Handles speech-to-text conversion and audio processing

import Foundation
import Speech
@preconcurrency import AVFAudio

enum TranscriptionError: LocalizedError {
    case localeNotSupported
    case assetInstallationFailed(Error)
    case audioSetupFailed
    case formatConversionFailed
    case transcriptionFailed(Error)
    case analysisFailed(Error)
    
    var errorDescription: String? {
        switch self {
        case .localeNotSupported:
            return "Current language is not supported"
        case .assetInstallationFailed(let error):
            return "Failed to install language assets: \(error.localizedDescription)"
        case .audioSetupFailed:
            return "Failed to setup audio recording"
        case .formatConversionFailed:
            return "Failed to convert audio format"
        case .transcriptionFailed(let error):
            return "Transcription error: \(error.localizedDescription)"
        case .analysisFailed(let error):
            return "Analysis error: \(error.localizedDescription)"
        }
    }
}

actor TranscriptionService {
    // Recording session state (reset each time)
    private var audioEngine: AVAudioEngine?
    private var inputNode: AVAudioInputNode?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var analyzerTask: Task<Void, Never>?
    private var transcriptionTask: Task<Void, Never>?
    
    // Persistent state (initialized once, reused)
    private var analyzer: SpeechAnalyzer?
    private var transcriber: SpeechTranscriber?
    private var audioFormat: AVAudioFormat?
    private var isInitialized = false
    
    typealias TranscriptionHandler = (String) -> Void
    typealias ErrorHandler = (Error) -> Void
    
    func initialize() async throws {
        guard !isInitialized else { 
            print("🔄 TranscriptionService already initialized, skipping...")
            return 
        }
        
        print("🚀 Initializing TranscriptionService for the first time...")
        
        // Step 1: Find supported locale equivalent to en-US
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")) else {
            throw TranscriptionError.localeNotSupported
        }
        print("🌍 Found supported locale: \(locale.identifier) (equivalent to en-US)")
        
        // Step 2: Create transcriber
        transcriber = SpeechTranscriber(locale: locale,
                                      transcriptionOptions: [],
                                      reportingOptions: [.volatileResults],
                                      attributeOptions: [.audioTimeRange])
        
        // Step 3: Check and install assets if needed (this is the expensive part!)
        if let transcriber = transcriber {
            try await installAssetsIfNeeded(for: transcriber, locale: locale)
        }
        
        // Step 4: Setup audio format
        guard let transcriber = transcriber,
              let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw TranscriptionError.audioSetupFailed
        }
        audioFormat = format
        
        // Step 5: Create analyzer
        analyzer = SpeechAnalyzer(modules: [transcriber])
        
        // Step 6: Prepare analyzer (this is also expensive!)
        if let analyzer = analyzer {
            try await analyzer.prepareToAnalyze(in: format)
        }
        
        isInitialized = true
        print("✅ TranscriptionService initialization complete!")
    }
    
    private func installAssetsIfNeeded(for transcriber: SpeechTranscriber, locale: Locale) async throws {
        let installedLocales = await SpeechTranscriber.installedLocales
        let isInstalled = Set(installedLocales).contains(locale)
        
        print("🔍 Checking assets for locale: \(locale.identifier)")
        print("🔍 Installed locales: \(installedLocales.map(\.identifier))")
        print("🔍 Is installed: \(isInstalled)")
        
        if !isInstalled {
            print("📥 Starting asset download for \(locale.identifier)...")
            if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                try await request.downloadAndInstall()
                print("✅ Asset download completed for \(locale.identifier)")
            } else {
                print("⚠️ No asset installation request needed for \(locale.identifier)")
            }
        } else {
            print("✅ Assets already installed for \(locale.identifier)")
        }
    }
    
    func startRecording(onTranscription: @escaping TranscriptionHandler,
                       onError: @escaping ErrorHandler) async throws {
        // Ensure we're initialized (this will only run once)
        try await initialize()
        
        guard let analyzer = analyzer,
              let transcriber = transcriber,
              let analyzerFormat = audioFormat else {
            throw TranscriptionError.audioSetupFailed
        }
        
        // Setup audio engine
        audioEngine = AVAudioEngine()
        inputNode = audioEngine?.inputNode
        
        guard let audioEngine = audioEngine,
              let inputNode = inputNode else {
            throw TranscriptionError.audioSetupFailed
        }
        
        // Get native format and create converter
        let nativeFormat = inputNode.outputFormat(forBus: 0)
        guard let converter = AVAudioConverter(from: nativeFormat, to: analyzerFormat) else {
            throw TranscriptionError.formatConversionFailed
        }
        
        // Create input stream
        let (inputSequence, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
        inputContinuation = continuation
        
        // Install tap
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: nativeFormat) { [weak self] buffer, time in
            guard let self = self else { return }
            Task {
                await self.processTap(buffer: buffer,
                                   time: time,
                                   nativeFormat: nativeFormat,
                                   analyzerFormat: analyzerFormat,
                                   converter: converter,
                                   continuation: continuation)
            }
        }
        
        // Start analysis
        analyzerTask = Task {
            do {
                let lastSampleTime = try await analyzer.analyzeSequence(inputSequence)
                try await analyzer.finalize(through: lastSampleTime)
                try await analyzer.finalizeAndFinishThroughEndOfInput()
            } catch {
                if !Task.isCancelled {
                    onError(TranscriptionError.analysisFailed(error))
                }
            }
        }
        
        // Handle transcription
        transcriptionTask = Task {
            do {
                var finalText = AttributedString()
                for try await result in transcriber.results {
                    if result.isFinal {
                        finalText.append(result.text)
                        onTranscription(String(finalText.characters))
                    }
                }
            } catch {
                if !Task.isCancelled {
                    onError(TranscriptionError.transcriptionFailed(error))
                }
            }
        }
        
        // Start audio engine
        try audioEngine.start()
    }
    
    private func processTap(buffer: AVAudioPCMBuffer,
                          time: AVAudioTime,
                          nativeFormat: AVAudioFormat,
                          analyzerFormat: AVAudioFormat,
                          converter: AVAudioConverter,
                          continuation: AsyncStream<AnalyzerInput>.Continuation) async {
        let frameCount = AVAudioFrameCount(Double(buffer.frameLength) * analyzerFormat.sampleRate / nativeFormat.sampleRate)
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: analyzerFormat, frameCapacity: frameCount) else { return }
        
        var error: NSError?
        converter.convert(to: outputBuffer, error: &error) { inNumPackets, outStatus in
            outStatus.pointee = .haveData
            return buffer
        }
        
        if error == nil {
            let cmTime = CMTime(seconds: time.audioTimeStamp.mSampleTime / Double(nativeFormat.sampleRate),
                              preferredTimescale: 44100)
            let input = AnalyzerInput(buffer: outputBuffer, bufferStartTime: cmTime)
            continuation.yield(input)
        }
    }
    
    func stopRecording() async {
        // Stop audio engine
        audioEngine?.stop()
        inputNode?.removeTap(onBus: 0)
        
        // Close input stream
        inputContinuation?.finish()
        
        // Wait for final results
        try? await Task.sleep(for: .milliseconds(500))
        
        // Cancel tasks
        analyzerTask?.cancel()
        transcriptionTask?.cancel()
        
        // Cleanup session state only (keep analyzer, transcriber, audioFormat for reuse)
        audioEngine = nil
        inputNode = nil
        inputContinuation = nil
        analyzerTask = nil
        transcriptionTask = nil
        
        print("🛑 Recording session cleaned up (keeping initialized components for reuse)")
    }
}
