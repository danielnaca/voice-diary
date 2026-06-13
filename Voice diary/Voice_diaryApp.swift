//
//  Voice_diaryApp.swift
//  Voice diary
//
//  Core responsibility: App entry point. Builds the SwiftData container, gates
//  on iCloud availability, then routes to onboarding or the main UI.

import SwiftData
import SwiftUI

@main
struct Voice_diaryApp: App {
    let modelContainer: ModelContainer = {
        do {
            let config = ModelConfiguration(
                cloudKitDatabase: .private("iCloud.co.uk.cursive.Voice-diary")
            )
            return try ModelContainer(for: Recording.self, Summary.self, configurations: config)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(modelContainer)
    }
}

private struct RootView: View {
    @State private var transcription = TranscriptionService.shared
    @State private var account = CloudAccountService.shared
    @State private var hasPassedAccountGate = false

    var body: some View {
        Group {
            if hasPassedAccountGate {
                appBody
            } else {
                gateBody
            }
        }
        .animation(.default, value: hasPassedAccountGate)
        .task {
            await account.check()
        }
        .onChange(of: account.status) { _, new in
            if new == .available {
                hasPassedAccountGate = true
            }
        }
    }

    @ViewBuilder
    private var gateBody: some View {
        switch account.status {
        case .unknown:
            ProgressView("Checking iCloud…")
                .progressViewStyle(.circular)
        case .available:
            // Transient — onChange will flip the flag; show progress meanwhile.
            ProgressView()
        default:
            CloudAccountGateView()
        }
    }

    @ViewBuilder
    private var appBody: some View {
        switch transcription.readiness {
        case .ready:
            ContentView()
        default:
            OnboardingView()
        }
    }
}
