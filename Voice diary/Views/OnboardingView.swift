//
//  OnboardingView.swift
//  Voice diary
//
//  Core responsibility: First-launch screen that downloads + compiles the speech model.

import Network
import SwiftUI

struct OnboardingView: View {
    @State private var service = TranscriptionService.shared
    @State private var connection = ConnectionStatus.unknown
    @State private var userAcceptedCellular = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(.blue)

            Text("Setting up Voice Diary")
                .font(.title2)
                .bold()

            Text("We download the speech model so your recordings never leave your device.\n\nThis takes about 460 MB and happens once.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Spacer()

            content

            Spacer()
        }
        .padding()
        .task {
            startMonitoringConnection()
            await maybeStartLoad()
        }
        .onChange(of: connection) { _, _ in
            Task { await maybeStartLoad() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch service.readiness {
        case .notStarted:
            if connection == .cellular && !userAcceptedCellular {
                cellularPrompt
            } else if connection == .unavailable {
                offlineMessage
            } else {
                ProgressView()
            }

        case .loading(let fraction, let phase):
            VStack(spacing: 12) {
                ProgressView(value: fraction)
                    .progressViewStyle(.linear)
                Text(phase.label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("\(Int(fraction * 100))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 32)

        case .ready:
            ProgressView()

        case .failed(let message):
            VStack(spacing: 12) {
                Text("Setup failed")
                    .font(.headline)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Try Again") {
                    Task { await service.retryLoad() }
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 8)
            }
            .padding(.horizontal, 32)
        }
    }

    private var cellularPrompt: some View {
        VStack(spacing: 12) {
            Label("You're on cellular", systemImage: "antenna.radiowaves.left.and.right")
                .font(.subheadline)
            Text("The model download is large (~460 MB). We recommend wifi.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Download Anyway") {
                userAcceptedCellular = true
                Task { await service.loadModel() }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 32)
    }

    private var offlineMessage: some View {
        VStack(spacing: 8) {
            Label("No internet connection", systemImage: "wifi.slash")
                .font(.subheadline)
            Text("Connect to wifi or cellular to download the speech model.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
    }

    private func maybeStartLoad() async {
        guard case .notStarted = service.readiness else { return }
        switch connection {
        case .wifi:
            await service.loadModel()
        case .cellular where userAcceptedCellular:
            await service.loadModel()
        default:
            break
        }
    }

    private func startMonitoringConnection() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { path in
            let next: ConnectionStatus
            if path.status != .satisfied {
                next = .unavailable
            } else if path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet) {
                next = .wifi
            } else if path.usesInterfaceType(.cellular) {
                next = .cellular
            } else {
                next = .wifi
            }
            Task { @MainActor in
                connection = next
            }
        }
        monitor.start(queue: DispatchQueue(label: "voicediary.network-monitor"))
    }
}

private enum ConnectionStatus: Equatable {
    case unknown
    case wifi
    case cellular
    case unavailable
}
