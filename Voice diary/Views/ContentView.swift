//
//  ContentView.swift
//  Voice diary
//
//  Core responsibility: Main view for voice recording interface

import SwiftUI

struct ContentView: View {
    @State private var viewModel = TranscriptionViewModel()
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Voice Diary POC")
                .font(.title)
            
            if viewModel.isInitializing {
                ProgressView("Initializing speech recognition...")
            } else {
                // Transcription output
                Text(viewModel.transcribedText.isEmpty ? "No transcription yet" : viewModel.transcribedText)
                    .frame(maxWidth: .infinity, minHeight: 100)
                    .padding()
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(8)
                
                if let error = viewModel.error {
                    Text(error)
                        .foregroundColor(.red)
                        .font(.caption)
                }
                
                // Record button
                Button(action: {
                    Task {
                        await viewModel.toggleRecording()
                    }
                }) {
                    Text(viewModel.buttonTitle)
                        .foregroundColor(.white)
                        .padding()
                        .background(viewModel.isRecording ? Color.red : Color.blue)
                        .cornerRadius(8)
                }
                .disabled(viewModel.isInitializing)
            }
            
            // Debug logs
            ScrollView {
                VStack(alignment: .leading) {
                    ForEach(viewModel.logs, id: \.self) { log in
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
            await viewModel.initialize()
        }
    }
}
