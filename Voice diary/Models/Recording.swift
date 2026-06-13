//
//  Recording.swift
//  Voice diary
//
//  Core responsibility: SwiftData model for a voice recording.

import Foundation
import SwiftData

@Model
final class Recording {
    // All properties have defaults so CloudKit can always materialize a record.
    var id: UUID = UUID()
    var text: String = ""
    var timestamp: Date = Date()
    var duration: TimeInterval = 0

    init(id: UUID = UUID(), text: String = "", timestamp: Date = Date(), duration: TimeInterval = 0) {
        self.id = id
        self.text = text
        self.timestamp = timestamp
        self.duration = duration
    }
}
