//
//  ContentView.swift
//  Voice diary
//
//  Core responsibility: Simple proof of concept for speech recording

import SwiftUI
import Speech
import AVFAudio

@Observable class TranscriptionState {
    enum RecordingState {
        case idle
        case recording
    }
    
    var transcribedText = ""
    var recordingState = RecordingState.idle
    var isInitializing = true
    var logs: [String] = []
    var error: String?
    
    // Keep references to important objects
    var transcriber: SpeechTranscriber?
    var analyzer: SpeechAnalyzer?
    var audioFormat: AVAudioFormat?
    var audioEngine: AVAudioEngine?
    var inputNode: AVAudioInputNode?
    var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    
    // Task references for proper cancellation
    var analyzerTask: Task<Void, Never>?
    var transcriptionTask: Task<Void, Never>?
    
    var buttonTitle: String {
        switch recordingState {
        case .idle: return "Start Recording"
        case .recording: return "Stop Recording"
        }
    }
    
    func addLog(_ message: String, debugOnly: Bool = false) {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/dd/yyyy, HH:mm:ss"
        let timestamp = formatter.string(from: Date())
        let logMessage = "\(timestamp): \(message)"
        
        // Always add to UI logs unless debugOnly
        if !debugOnly {
            logs.append(logMessage)
        }
        
        // Always print to console with more context
        print("🗣 [\(recordingState)] \(logMessage)")
    }
    
    func cleanup() {
        transcriber = nil
        analyzer = nil
        audioEngine = nil
        inputNode = nil
        inputContinuation = nil
        analyzerTask?.cancel()
        transcriptionTask?.cancel()
        analyzerTask = nil
        transcriptionTask = nil
    }
}

struct ContentView: View {
    @State private var state = TranscriptionState()
    
    init() {
        print("🚀 App: ContentView initialization started")
    }
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Voice Diary POC")
                .font(.title)
            
            if state.isInitializing {
                ProgressView("Initializing speech recognition...")
            } else {
                // Transcription output
                Text(state.transcribedText.isEmpty ? "No transcription yet" : state.transcribedText)
                    .frame(maxWidth: .infinity, minHeight: 100)
                    .padding()
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(8)
                
                if let error = state.error {
                    Text(error)
                        .foregroundColor(.red)
                        .font(.caption)
                }
                
                // Record button
                Button(action: {
                    state.addLog("Button pressed while in state: \(state.recordingState)", debugOnly: true)
                    switch state.recordingState {
                    case .recording:
                        state.addLog("🔴 Stop recording requested", debugOnly: true)
                        stopRecording()
                    case .idle:
                        state.addLog("🔵 Start recording requested", debugOnly: true)
                        startRecording()
                    default:
                        state.addLog("⚠️ Button pressed in unexpected state", debugOnly: true)
                        break
                    }
                }) {
                    Text(state.buttonTitle)
                        .foregroundColor(.white)
                        .padding()
                        .background(state.recordingState == .recording ? Color.red : Color.blue)
                        .cornerRadius(8)
                }
                .disabled(state.isInitializing)
            }
            
            // Debug logs
            ScrollView {
                VStack(alignment: .leading) {
                    ForEach(state.logs, id: \.self) { log in
                        Text(log)
                            .font(.system(.footnote, design: .monospaced))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.black.opacity(0.05))
            .cornerRadius(8)
        }
        .padding()
        .task {
            await initializeTranscription()
        }
    }
    
    private func initializeTranscription() async {
        print("🚀 App: Starting full initialization sequence")
        state.addLog("Starting initialization...")
        
        // Step 1: Check locale support
        print("🚀 App: Checking locale support...")
        let supportedLocales = await SpeechTranscriber.supportedLocales
        print("🚀 App: Found \(supportedLocales.count) supported locales")
        guard let locale = supportedLocales.first(where: { $0.identifier == Locale.current.identifier }) else {
            state.error = "Current language is not supported"
            state.addLog("Language not supported")
            return
        }
        state.addLog("Locale supported: \(locale.identifier)")
        
        // Step 2: Create transcriber with offline transcription
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [])
        state.transcriber = transcriber
        state.addLog("Transcriber created")
        
        // Step 3: Check and install assets if needed
        let isInstalled = await Set(SpeechTranscriber.installedLocales).contains(locale)
        if isInstalled {
            state.addLog("Language assets already installed")
        } else {
            do {
                if let installRequest = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                    state.addLog("Downloading language assets...")
                    try await installRequest.downloadAndInstall()
                    state.addLog("Assets installed")
                }
            } catch {
                state.error = "Failed to install language assets: \(error.localizedDescription)"
                state.addLog("Asset installation failed")
                return
            }
        }
        
        // Step 4: Get best available audio format
        guard let audioFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            state.error = "Failed to get compatible audio format"
            state.addLog("Audio format initialization failed")
            return
        }
        state.audioFormat = audioFormat
        state.addLog("Audio format configured: \(audioFormat.sampleRate)Hz, \(audioFormat.channelCount) channels")
        
        // Step 5: Create analyzer with transcriber
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        state.analyzer = analyzer
        state.addLog("Analyzer created")
        
        // Step 6: Prepare analyzer for better responsiveness
        do {
            print("🚀 App: Starting analyzer preparation...")
            var progress: Progress?
            try await analyzer.prepareToAnalyze(in: audioFormat, withProgressReadyHandler: { p in
                progress = p
                print("🚀 App: Preparation progress available: \(p.completedUnitCount)/\(p.totalUnitCount)")
            })
            if let p = progress {
                print("🚀 App: Final preparation status: \(p.completedUnitCount)/\(p.totalUnitCount)")
            }
            state.addLog("Analyzer prepared")
        } catch {
            state.error = "Failed to prepare analyzer: \(error.localizedDescription)"
            state.addLog("Analyzer preparation failed")
            print("🚀 App: Analyzer preparation failed: \(error)")
            return
        }
        
        state.isInitializing = false
        state.addLog("Initialization complete")
    }
    
    private func startRecording() {
        Task {
            do {
                state.recordingState = .recording
                state.addLog("Starting recording...")
                
                // Create fresh transcriber and analyzer for each session
                guard let locale = await SpeechTranscriber.supportedLocales.first(where: { $0.identifier == Locale.current.identifier }) else {
                    throw NSError(domain: "VoiceDiary", code: 0, userInfo: [NSLocalizedDescriptionKey: "Language not supported"])
                }
                
                let transcriber = SpeechTranscriber(locale: locale,
                                              transcriptionOptions: [],
                                              reportingOptions: [.volatileResults],
                                              attributeOptions: [.audioTimeRange])
                let analyzer = SpeechAnalyzer(modules: [transcriber])
                
                state.transcriber = transcriber
                state.analyzer = analyzer
                
                // Create audio engine if needed
                if state.audioEngine == nil {
                    state.audioEngine = AVAudioEngine()
                    state.inputNode = state.audioEngine?.inputNode
                }
                
                guard let audioEngine = state.audioEngine,
                      let inputNode = state.inputNode,
                      let analyzerFormat = state.audioFormat else {
                    throw NSError(domain: "VoiceDiary", code: 1, userInfo: [NSLocalizedDescriptionKey: "Audio setup failed"])
                }
                
                // Get native input format
                let nativeFormat = inputNode.outputFormat(forBus: 0)
                state.addLog("Native format: \(nativeFormat.sampleRate)Hz, \(nativeFormat.channelCount) channels")
                
                // Create format converter
                let converter = AVAudioConverter(from: nativeFormat, to: analyzerFormat)
                guard let converter = converter else {
                    throw NSError(domain: "VoiceDiary", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create format converter"])
                }
                
                // Create input stream
                let (inputSequence, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
                state.inputContinuation = continuation
                
                // Install tap on input node
                inputNode.installTap(onBus: 0, bufferSize: 1024, format: nativeFormat) { buffer, time in
                    // Create output buffer
                    let frameCount = AVAudioFrameCount(Double(buffer.frameLength) * analyzerFormat.sampleRate / nativeFormat.sampleRate)
                    guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: analyzerFormat,
                                                            frameCapacity: frameCount) else { return }
                    
                    var error: NSError?
                    converter.convert(to: outputBuffer, error: &error) { inNumPackets, outStatus in
                        outStatus.pointee = .haveData
                        return buffer
                    }
                    
                    if let error = error {
                        state.addLog("Conversion error: \(error.localizedDescription)")
                        return
                    }
                    
                    // Calculate correct time
                    let cmTime = CMTime(seconds: time.audioTimeStamp.mSampleTime / Double(nativeFormat.sampleRate),
                                      preferredTimescale: 44100)
                    
                    let input = AnalyzerInput(buffer: outputBuffer, bufferStartTime: cmTime)
                    continuation.yield(input)
                }
                
                // Start analysis
                guard let analyzer = state.analyzer,
                      let transcriber = state.transcriber else { return }
                
                state.addLog("Starting analysis...")
                
                // Create analyzer task to handle the input sequence
                state.analyzerTask = Task {
                    do {
                        // Start analyzing the input sequence
                        try await analyzer.analyzeSequence(inputSequence)
                        
                        // Finalize when input is done
                        try await analyzer.finalizeAndFinishThroughEndOfInput()
                        state.addLog("Analysis finalized")
                    } catch {
                        if !Task.isCancelled {
                            state.error = "Analysis error: \(error.localizedDescription)"
                            state.addLog("Analysis error: \(error.localizedDescription)")
                        }
                    }
                }
                
                // Create separate task for handling transcription results
                state.transcriptionTask = Task {
                    do {
                        var finalText = AttributedString()
                        
                        for try await result in transcriber.results {
                            if result.isFinal {
                                finalText.append(result.text)
                                state.transcribedText = String(finalText.characters)
                                state.addLog("📝 Transcribed: \(String(result.text.characters))")
                            }
                        }
                    } catch {
                        if !Task.isCancelled {
                            state.error = "Transcription error: \(error.localizedDescription)"
                            state.addLog("Transcription error: \(error.localizedDescription)")
                        }
                    }
                }
                
                // Start audio engine last
                try audioEngine.start()
                state.addLog("Audio engine started")
                state.recordingState = .recording
            } catch {
                state.error = error.localizedDescription
                state.addLog("Recording failed: \(error.localizedDescription)")
                state.recordingState = .idle
            }
        }
    }
    
    private func stopRecording() {
        Task {
            do {
                state.addLog("Stopping recording...")
                
                // Stop audio engine first
                state.audioEngine?.stop()
                state.inputNode?.removeTap(onBus: 0)
                state.addLog("Audio engine stopped")
                
                // Close input stream
                state.inputContinuation?.finish()
                
                // Wait a bit for final results
                try await Task.sleep(for: .milliseconds(500))
                
                // Cancel ongoing tasks
                state.analyzerTask?.cancel()
                state.transcriptionTask?.cancel()
                
                // Finalize analysis
                if let analyzer = state.analyzer {
                    try await analyzer.finalizeAndFinishThroughEndOfInput()
                    state.addLog("Analysis finalized")
                }
                
                // Clean up resources and reset state
                state.cleanup()
                state.recordingState = .idle
            } catch {
                state.error = error.localizedDescription
                state.addLog("Error finalizing: \(error.localizedDescription)")
                state.recordingState = .idle
            }
        }
    }
}

#Preview {
    ContentView()
}
