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
    @Published var isInitializing = true
    @Published var error: String?
    @Published var logs: [String] = []
    
    var buttonTitle: String {
        isRecording ? "Stop Recording" : "Start Recording"
    }
    
    // MARK: - Private Properties
    
    private let transcriptionService = TranscriptionService()
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/dd/yyyy, HH:mm:ss"
        return formatter
    }()
    
    // MARK: - Public Methods
    
    func initialize() async {
        await MainActor.run { addLog("Starting initialization...") }
        do {
            try await transcriptionService.initialize()
            await MainActor.run {
                isInitializing = false
                addLog("Initialization complete")
            }
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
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
        await MainActor.run { 
            addLog("Starting recording...")
            isRecording = true
        }
        do {
            try await transcriptionService.startRecording(
                onTranscription: { [weak self] text in
                    Task { @MainActor in
                        self?.transcribedText = text
                        self?.addLog("📝 Transcribed: \(text)")
                    }
                },
                onError: { [weak self] error in
                    Task { @MainActor in
                        self?.error = error.localizedDescription
                        self?.addLog("Error: \(error.localizedDescription)")
                    }
                }
            )
        } catch {
            await MainActor.run {
                self.error = error.localizedDescription
                addLog("Failed to start recording: \(error.localizedDescription)")
                isRecording = false
            }
        }
    }
    
    private func stopRecording() async {
        await MainActor.run { addLog("Stopping recording...") }
        await transcriptionService.stopRecording()
        await MainActor.run { isRecording = false }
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
