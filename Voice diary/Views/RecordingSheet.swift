//
//  RecordingSheet.swift
//  Voice diary
//
//  Core responsibility: Full-height sheet shown while recording and transcribing.

import SwiftUI

struct RecordingSheet: View {
    let onSave: (Recording) -> Void

    @State private var service = TranscriptionService.shared
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            switch service.recordingState {
            case .recording:
                recordingContent
            case .transcribing:
                transcribingContent
            case .idle:
                // Parent dismisses on this state; render nothing.
                Color.clear
            }

            Spacer()

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
        }
        .padding()
        .presentationDragIndicator(.hidden)
    }

    private var recordingContent: some View {
        VStack(spacing: 32) {
            Text("Recording")
                .font(.title2)
                .bold()

            WaveformView(levels: service.recentLevels)
                .frame(height: 120)
                .padding(.horizontal)

            Button(action: stop) {
                ZStack {
                    Circle()
                        .stroke(.red, lineWidth: 4)
                        .frame(width: 96, height: 96)
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.red)
                        .frame(width: 36, height: 36)
                }
            }
            .accessibilityLabel("Stop recording")
        }
    }

    private var transcribingContent: some View {
        VStack(spacing: 24) {
            TranscribingPulse()
                .frame(width: 96, height: 96)

            Text("Transcribing…")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }

    private func stop() {
        Task {
            do {
                let recording = try await service.stopRecording()
                onSave(recording)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct TranscribingPulse: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .stroke(.blue.opacity(0.5), lineWidth: 3)
                    .scaleEffect(animate ? 1.5 : 0.5)
                    .opacity(animate ? 0 : 1)
                    .animation(
                        .easeOut(duration: 1.5)
                            .repeatForever(autoreverses: false)
                            .delay(Double(i) * 0.5),
                        value: animate
                    )
            }
            Circle()
                .fill(.blue)
                .frame(width: 40, height: 40)
        }
        .onAppear { animate = true }
    }
}
