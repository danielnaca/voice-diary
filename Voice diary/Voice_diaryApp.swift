//
//  Voice_diaryApp.swift
//  Voice diary
//
//  Core responsibility: App entry point

import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.voicediary", category: "lifecycle")

@main
struct Voice_diaryApp: App {
    init() {
        let timestamp = DateFormatter()
        timestamp.dateFormat = "M/dd/yyyy, HH:mm:ss.SSS"
        print("📱 [\(timestamp.string(from: Date()))] App: Application init started")
        logger.info("Application initialization started")
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    let timestamp = DateFormatter()
                    timestamp.dateFormat = "M/dd/yyyy, HH:mm:ss.SSS"
                    print("📱 [\(timestamp.string(from: Date()))] App: ContentView appeared")
                    logger.info("ContentView appeared")
                }
        }
    }
}
