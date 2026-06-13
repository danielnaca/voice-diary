//
//  CloudAccountService.swift
//  Voice diary
//
//  Core responsibility: Tracks iCloud account availability for the hard sign-in gate.

import CloudKit
import Foundation
import os.log

private let logger = Logger(subsystem: "com.voicediary", category: "icloud")

enum CloudAccountStatus: Equatable {
    case unknown
    case available
    case notSignedIn
    case restricted
    case error(String)
}

@MainActor
@Observable
final class CloudAccountService {
    static let shared = CloudAccountService()

    private(set) var status: CloudAccountStatus = .unknown

    private init() {
        NotificationCenter.default.addObserver(
            forName: .CKAccountChanged,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                await CloudAccountService.shared.check()
            }
        }
    }

    func check() async {
        do {
            let accountStatus = try await CKContainer.default().accountStatus()
            switch accountStatus {
            case .available:
                status = .available
            case .noAccount:
                status = .notSignedIn
            case .restricted:
                status = .restricted
            case .couldNotDetermine, .temporarilyUnavailable:
                status = .restricted
            @unknown default:
                status = .restricted
            }
            logger.info("iCloud status: \(String(describing: accountStatus.rawValue))")
        } catch {
            logger.error("iCloud check failed: \(error.localizedDescription)")
            status = .error(error.localizedDescription)
        }
    }
}
