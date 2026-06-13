//
//  Summary.swift
//  Voice diary
//
//  Core responsibility: Cached Gemini-generated summary for a Day/Week/Month bucket.

import Foundation
import SwiftData

@Model
final class Summary {
    var id: UUID = UUID()
    /// Stable key — e.g. "day:2025-05-24", "week:2025-W21", "month:2025-05".
    var bucketKey: String = ""
    /// "day" | "week" | "month" — stored as String for CloudKit compatibility.
    var grain: String = ""
    var text: String = ""
    /// Cheap invalidation signal — if the bucket's current recording count differs, regenerate.
    var recordingCount: Int = 0
    var generatedAt: Date = Date()

    init(
        id: UUID = UUID(),
        bucketKey: String = "",
        grain: String = "",
        text: String = "",
        recordingCount: Int = 0,
        generatedAt: Date = Date()
    ) {
        self.id = id
        self.bucketKey = bucketKey
        self.grain = grain
        self.text = text
        self.recordingCount = recordingCount
        self.generatedAt = generatedAt
    }
}
