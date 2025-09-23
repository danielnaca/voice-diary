//
//  TranscriptionViewModel.swift
//  Voice diary
//
//  Core responsibility: Manages transcription state and UI updates

import Foundation
import SwiftUI

@Observable
class TranscriptionViewModel {
    // MARK: - Public Properties
    
    var transcribedText = ""
    var isRecording = false
    var isInitializing = true
    var error: String?
    var logs: [String] = []
    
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
        addLog("Starting initialization...")
        do {
            try await transcriptionService.initialize()
            isInitializing = false
            addLog("Initialization complete")
        } catch {
            self.error = error.localizedDescription
            addLog("Initialization failed: \(error.localizedDescription)")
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
        addLog("Starting recording...")
        do {
            isRecording = true
            try await transcriptionService.startRecording(
                onTranscription: { [weak self] text in
                    self?.transcribedText = text
                    self?.addLog("📝 Transcribed: \(text)")
                },
                onError: { [weak self] error in
                    self?.error = error.localizedDescription
                    self?.addLog("Error: \(error.localizedDescription)")
                }
            )
        } catch {
            self.error = error.localizedDescription
            addLog("Failed to start recording: \(error.localizedDescription)")
            isRecording = false
        }
    }
    
    private func stopRecording() async {
        addLog("Stopping recording...")
        await transcriptionService.stopRecording()
        isRecording = false
    }
    
    private func addLog(_ message: String) {
        let timestamp = dateFormatter.string(from: Date())
        let state = isRecording ? "recording" : "idle"
        let logMessage = "\(timestamp): \(message)"
        
        logs.append(logMessage)
        print("🗣 [\(state)] \(logMessage)")
    }
}
