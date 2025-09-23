//
//  ContentView.swift
//  Voice diary
//
//  Core responsibility: Simple proof of concept for speech recording

import SwiftUI
import Speech
import AVFAudio

@Observable
class TranscriptionState {
    var transcribedText = ""
    var isRecording = false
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
    
    func addLog(_ message: String) {
        logs.append("\(Date().formatted()): \(message)")
    }
}

struct ContentView: View {
    @State private var state = TranscriptionState()
    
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
                    if state.isRecording {
                        stopRecording()
                    } else {
                        startRecording()
                    }
                }) {
                    Text(state.isRecording ? "Stop Recording" : "Start Recording")
                        .foregroundColor(.white)
                        .padding()
                        .background(state.isRecording ? Color.red : Color.blue)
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
        state.addLog("Starting initialization...")
        
        // Step 1: Check locale support
        guard let locale = await SpeechTranscriber.supportedLocales.first(where: { $0.identifier == Locale.current.identifier }) else {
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
            try await analyzer.prepareToAnalyze(in: audioFormat)
            state.addLog("Analyzer prepared")
        } catch {
            state.error = "Failed to prepare analyzer: \(error.localizedDescription)"
            state.addLog("Analyzer preparation failed")
            return
        }
        
        state.isInitializing = false
        state.addLog("Initialization complete")
    }
    
    private func startRecording() {
        Task {
            do {
                state.isRecording = true
                state.addLog("Starting recording...")
                
                // Create audio engine if needed
                if state.audioEngine == nil {
                    state.audioEngine = AVAudioEngine()
                    state.inputNode = state.audioEngine?.inputNode
                }
                
                guard let audioEngine = state.audioEngine,
                      let inputNode = state.inputNode,
                      let audioFormat = state.audioFormat else {
                    throw NSError(domain: "VoiceDiary", code: 1, userInfo: [NSLocalizedDescriptionKey: "Audio setup failed"])
                }
                
                // Create input stream
                let (inputSequence, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
                state.inputContinuation = continuation
                
                // Install tap on input node
                inputNode.installTap(onBus: 0, bufferSize: 1024, format: audioFormat) { buffer, time in
                    let input = AnalyzerInput(buffer: buffer, bufferStartTime: time)
                    continuation.yield(input)
                }
                
                // Start audio engine
                try audioEngine.start()
                state.addLog("Audio engine started")
                
                // Start analysis
                guard let analyzer = state.analyzer else { return }
                try await analyzer.analyzeSequence(inputSequence)
                
                // Handle transcription results
                guard let transcriber = state.transcriber else { return }
                for try await result in transcriber.results {
                    if result.isFinal {
                        state.transcribedText = String(result.text.characters)
                        state.addLog("Received transcription")
                    }
                }
            } catch {
                state.error = error.localizedDescription
                state.addLog("Recording failed: \(error.localizedDescription)")
                state.isRecording = false
            }
        }
    }
    
    private func stopRecording() {
        state.isRecording = false
        state.addLog("Stopping recording...")
        
        // Stop audio engine
        state.audioEngine?.stop()
        state.inputNode?.removeTap(onBus: 0)
        state.addLog("Audio engine stopped")
        
        // Close input stream
        state.inputContinuation?.finish()
        state.inputContinuation = nil
        
        // Finalize analysis
        Task {
            do {
                if let analyzer = state.analyzer {
                    try await analyzer.finalizeAndFinishThroughEndOfInput()
                    state.addLog("Analysis finalized")
                }
            } catch {
                state.error = error.localizedDescription
                state.addLog("Error finalizing: \(error.localizedDescription)")
            }
        }
    }
}

#Preview {
    ContentView()
}
