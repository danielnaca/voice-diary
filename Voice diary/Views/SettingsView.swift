//
//  SettingsView.swift
//  Voice diary
//
//  Core responsibility: Manage the user's Gemini API key (BYOK).

import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var keyInput: String = ""
    @State private var savedKey: String?
    @State private var status: Status = .idle
    @State private var devActionMessage: String?

    enum Status: Equatable {
        case idle
        case testing
        case success
        case failed(String)
    }

    var body: some View {
        Form {
            Section {
                if let savedKey {
                    savedKeyRow(savedKey)
                } else {
                    pasteKeyRow
                }
            } header: {
                Text("Gemini API Key")
            } footer: {
                footerText
            }

            #if DEBUG
            Section {
                Button("Re-seed Mock Data (\(MockData.daysBack * MockData.entriesPerDay) entries)") {
                    MockData.reseed(in: modelContext)
                    devActionMessage = "Re-seeded \(MockData.daysBack * MockData.entriesPerDay) mock recordings."
                }
                Button("Clear Summary Cache") {
                    let count = MockData.clearSummaryCache(in: modelContext)
                    devActionMessage = "Cleared \(count) cached summaries — will regenerate on next view."
                }
                Button("Delete All Recordings", role: .destructive) {
                    MockData.deleteAll(in: modelContext)
                    devActionMessage = "Deleted all recordings."
                }
                if let devActionMessage {
                    Text(devActionMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Developer")
            } footer: {
                Text("Mock data writes to the real SwiftData store and syncs to iCloud. Trivial in storage but it'll propagate to other devices on the same Apple ID.")
            }
            #endif
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            savedKey = KeychainStore.loadGeminiKey()
            if savedKey != nil {
                status = .success
            }
        }
    }

    @ViewBuilder
    private func savedKeyRow(_ key: String) -> some View {
        HStack {
            Label("Key saved", systemImage: "checkmark.seal.fill")
                .foregroundStyle(.green)
            Spacer()
            Text(masked(key))
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
        }

        Button("Remove Key", role: .destructive) {
            do {
                try KeychainStore.deleteGeminiKey()
                savedKey = nil
                keyInput = ""
                status = .idle
            } catch {
                status = .failed(error.localizedDescription)
            }
        }
    }

    @ViewBuilder
    private var pasteKeyRow: some View {
        SecureField("Paste your key here", text: $keyInput)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .onSubmit { Task { await testAndSave() } }

        HStack {
            Button {
                Task { await testAndSave() }
            } label: {
                if status == .testing {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Testing…")
                    }
                } else {
                    Text("Test & Save")
                }
            }
            .disabled(keyInput.isEmpty || status == .testing)
        }

        if case .failed(let message) = status {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.red)
        }

        Link(destination: URL(string: "https://aistudio.google.com/apikey")!) {
            Label("Get a free key on Google AI Studio", systemImage: "arrow.up.right.square")
        }
    }

    @ViewBuilder
    private var footerText: some View {
        if savedKey == nil {
            VStack(alignment: .leading, spacing: 6) {
                Text("Voice Diary uses Google Gemini for AI summaries and search.")
                Text("Your key is yours — we don't host one. It's stored in iCloud Keychain and syncs across your devices. Your audio never leaves your device; only transcripts are sent to Google when you use AI features.")
            }
        } else {
            Text("Synced via iCloud Keychain across your devices.")
        }
    }

    // MARK: - Actions

    private func testAndSave() async {
        let trimmed = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        status = .testing
        let result = await GeminiClient(apiKey: trimmed).validateKey()
        switch result {
        case .valid:
            do {
                try KeychainStore.saveGeminiKey(trimmed)
                savedKey = trimmed
                keyInput = ""
                status = .success
            } catch {
                status = .failed(error.localizedDescription)
            }
        case .invalid(let reason):
            status = .failed(reason)
        }
    }

    private func masked(_ key: String) -> String {
        guard key.count > 8 else { return "••••" }
        return "\(key.prefix(4))••••\(key.suffix(4))"
    }
}
