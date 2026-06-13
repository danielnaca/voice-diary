//
//  TranscribeView.swift
//  Voice diary
//
//  Core responsibility: List of recordings with a record-row as the first item.

import SwiftData
import SwiftUI

struct TranscribeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Recording.timestamp, order: .reverse) private var recordings: [Recording]

    @State private var service = TranscriptionService.shared
    @State private var showRecordingSheet = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button(action: startRecording) {
                        recordRow
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }

                if !recordings.isEmpty {
                    Section("Recordings") {
                        ForEach(recordings) { recording in
                            RecordingRow(recording: recording)
                        }
                        .onDelete(perform: deleteRecordings)
                    }
                }
            }
            .navigationTitle("Voice Diary")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showRecordingSheet) {
                RecordingSheet { recording in
                    modelContext.insert(recording)
                    try? modelContext.save()
                }
                .interactiveDismissDisabled(true)
                .presentationDetents([.large])
            }
            .alert(
                "Couldn't start recording",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                ),
                actions: { Button("OK", role: .cancel) {} },
                message: { Text(errorMessage ?? "") }
            )
            .onChange(of: service.recordingState) { _, new in
                if new == .idle && showRecordingSheet {
                    showRecordingSheet = false
                }
            }
        }
    }

    private var recordRow: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(.red)
                    .frame(width: 48, height: 48)
                Image(systemName: "mic.fill")
                    .foregroundStyle(.white)
                    .font(.title3)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("New Recording")
                    .font(.headline)
                Text("Tap to start")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote)
                .foregroundStyle(.tertiary)
        }
    }

    private func startRecording() {
        do {
            try service.startRecording()
            showRecordingSheet = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteRecordings(at offsets: IndexSet) {
        for offset in offsets {
            modelContext.delete(recordings[offset])
        }
        try? modelContext.save()
    }
}

private struct RecordingRow: View {
    let recording: Recording

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(recording.text.isEmpty ? "(no speech detected)" : recording.text)
                .font(.body)
                .foregroundStyle(recording.text.isEmpty ? .secondary : .primary)
                .lineLimit(3)
            Text(Self.dateFormatter.string(from: recording.timestamp))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
