//
//  SummaryGenerator.swift
//  Voice diary
//
//  Core responsibility: Cache-first summary generator. Reads cached `Summary`
//  rows from SwiftData; if absent or stale, streams a fresh one from Gemini
//  and persists it (auto-syncs via CloudKit).

import Foundation
import SwiftData

enum SummaryEvent: Equatable {
    case cached(String)
    case streaming(String)
    case completed(String)
}

enum SummaryError: LocalizedError, Equatable {
    case noAPIKey
    case noContent

    var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return "Add a Gemini API key in Settings to enable summaries."
        case .noContent:
            return "Nothing to summarise yet."
        }
    }
}

@MainActor
enum SummaryGenerator {
    static func summary(for bucket: Bucket, in context: ModelContext) -> AsyncThrowingStream<SummaryEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    // Cache hit (and not stale)?
                    if let cached = fetchCached(key: bucket.key, in: context),
                       cached.recordingCount == bucket.recordings.count {
                        continuation.yield(.cached(cached.text))
                        continuation.finish()
                        return
                    }

                    let transcripts = bucket.recordings
                        .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }

                    guard !transcripts.isEmpty else {
                        throw SummaryError.noContent
                    }

                    guard let apiKey = KeychainStore.loadGeminiKey() else {
                        throw SummaryError.noAPIKey
                    }

                    let client = GeminiClient(apiKey: apiKey)
                    // Show a brief "writing" state so the cell doesn't look frozen.
                    continuation.yield(.streaming(""))

                    let text = try await client.summarize(
                        transcripts: transcripts,
                        period: bucket.title,
                        grain: bucket.grain
                    )
                    try Task.checkCancellation()

                    let final = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !final.isEmpty else {
                        throw SummaryError.noContent
                    }

                    persist(text: final, for: bucket, in: context)
                    continuation.yield(.completed(final))
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - Persistence helpers

    private static func fetchCached(key: String, in context: ModelContext) -> Summary? {
        var descriptor = FetchDescriptor<Summary>(
            predicate: #Predicate { $0.bucketKey == key }
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private static func persist(text: String, for bucket: Bucket, in context: ModelContext) {
        if let existing = fetchCached(key: bucket.key, in: context) {
            existing.text = text
            existing.recordingCount = bucket.recordings.count
            existing.generatedAt = Date()
        } else {
            let summary = Summary(
                bucketKey: bucket.key,
                grain: bucket.grain.rawValue,
                text: text,
                recordingCount: bucket.recordings.count,
                generatedAt: Date()
            )
            context.insert(summary)
        }
        try? context.save()
    }
}
