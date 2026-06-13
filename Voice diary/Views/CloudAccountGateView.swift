//
//  CloudAccountGateView.swift
//  Voice diary
//
//  Core responsibility: Hard sign-in gate when iCloud is unavailable.

import SwiftUI

struct CloudAccountGateView: View {
    @State private var account = CloudAccountService.shared

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "icloud.slash")
                .font(.system(size: 72))
                .foregroundStyle(.secondary)

            Text("Sign in to iCloud")
                .font(.title2)
                .bold()

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)

            Spacer()

            Button("Check Again") {
                Task { await account.check() }
            }
            .font(.footnote)
        }
        .padding()
    }

    private var message: String {
        switch account.status {
        case .notSignedIn:
            return "Voice Diary keeps your recordings safe and synced across your devices with iCloud. Sign in to iCloud in Settings to continue."
        case .restricted:
            return "iCloud isn't available on this device right now. Check Settings and try again."
        case .error(let message):
            return "Couldn't check iCloud: \(message)"
        case .unknown, .available:
            return ""
        }
    }
}
