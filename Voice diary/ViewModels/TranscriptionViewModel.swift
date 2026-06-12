//
//  TranscriptionViewModel.swift
//  Voice diary
//
//  Core responsibility: Manages transcription state and UI updates

import Foundation
import SwiftUI

class TranscriptionViewModel: ObservableObject {
    // MARK: - Published Properties
    
    @Published var transcribedText = ""
    @Published var isRecording = false
    @Published var isInitializing = false
    @Published var isInitialized = false
    @Published var error: String?
    @Published var logs: [String] = []
    @Published var recordings: [Recording] = []
    
    private let hapticFeedback = UINotificationFeedbackGenerator()
    
    var buttonTitle: String {
        if isInitializing {
            return "Initializing..."
        } else if isRecording {
            return "Stop Recording"
        } else if !isInitialized {
            return "Start Recording"
        } else {
            return "Start Recording"
        }
    }
    
    // MARK: - Private Properties
    
    private let transcriptionService = TranscriptionService()
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/dd/yyyy, HH:mm:ss"
        return formatter
    }()
    
    // MARK: - Public Methods
    
    private func initializeIfNeeded() async {
        guard !isInitialized && !isInitializing else { return }
        
        await MainActor.run { 
            isInitializing = true
            addLog("Starting initialization...") 
        }
        do {
            try await transcriptionService.initialize()
            await MainActor.run {
                isInitializing = false
                isInitialized = true
                addLog("Initialization complete")
            }
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
                isInitializing = false
                addLog("Initialization failed: \(error.localizedDescription)")
            }
        }
    }
    
    func toggleRecording() async {
        if isRecording {
            await stopRecording()
        } else {
            await startRecording()
        }
    }
    
    // MARK: - Private Methods
    
    private func startRecording() async {
        // Initialize on first use
        await initializeIfNeeded()
        
        guard isInitialized else {
            await MainActor.run {
                error = "Initialization failed. Please try again."
                addLog("Cannot start recording: not initialized")
            }
            return
        }
        
        await MainActor.run { 
            addLog("Starting recording...")
            isRecording = true
            hapticFeedback.prepare()
        }
        do {
            try await transcriptionService.startRecording(
                onTranscription: { [weak self] text in
                    Task { @MainActor in
                        self?.transcribedText = text
                        self?.addLog("📝 Transcribed: \(text)")
                        if let self = self, self.isRecording {
                            self.hapticFeedback.notificationOccurred(.success)
                        }
                    }
                },
                onError: { [weak self] error in
                    Task { @MainActor in
                        self?.error = error.localizedDescription
                        self?.addLog("Error: \(error.localizedDescription)")
                        self?.hapticFeedback.notificationOccurred(.error)
                    }
                }
            )
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
                addLog("Failed to start recording: \(error.localizedDescription)")
                isRecording = false
                hapticFeedback.notificationOccurred(.error)
            }
        }
    }
    
    private func stopRecording() async {
        await MainActor.run { addLog("Stopping recording...") }
        await transcriptionService.stopRecording()
        await MainActor.run { 
            if !transcribedText.isEmpty {
                let recording = Recording(text: transcribedText)
                recordings.insert(recording, at: 0) // Add to beginning of list
                addLog("Added recording: \(recording.id)")
            }
            transcribedText = ""
            isRecording = false 
        }
    }

    @MainActor
    private func addLog(_ message: String) {
        let timestamp = dateFormatter.string(from: Date())
        let state = isRecording ? "recording" : "idle"
        let logMessage = "\(timestamp): \(message)"
        
        logs.append(logMessage)
        print("🗣 [\(state)] \(logMessage)")
    }
}
