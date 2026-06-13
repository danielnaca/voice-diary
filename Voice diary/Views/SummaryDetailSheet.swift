//
//  SummaryDetailSheet.swift
//  Voice diary
//
//  Core responsibility: Bottom-sheet view of a bucket's full summary, for
//  focused reading without zooming in. Reuses SummaryGenerator (cache hit
//  returns instantly; a not-yet-generated bucket streams here too).

import SwiftData
import SwiftUI

struct SummaryDetailSheet: View {
    let bucket: Bucket

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var state: BucketRow.SummaryState = .pending

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(bucket.title)
                            .font(.title2)
                            .bold()
                        Text(bucket.countLabel)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    body(for: state)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("Summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task(id: bucket.id) {
            await generate()
        }
    }

    @ViewBuilder
    private func body(for state: BucketRow.SummaryState) -> some View {
        switch state {
        case .pending:
            HStack(spacing: 8) {
                ProgressView()
                Text("Preparing…")
                    .foregroundStyle(.secondary)
            }
        case .streaming(let text):
            Text(text.isEmpty ? "Writing…" : text)
                .font(.body)
        case .ready(let text):
            Text(text)
                .font(.body)
        case .noKey:
            VStack(alignment: .leading, spacing: 8) {
                Label("Gemini API key required", systemImage: "key.fill")
                    .font(.headline)
                Text("Add your key in Settings to generate summaries.")
                    .foregroundStyle(.secondary)
            }
        case .error(let message):
            VStack(alignment: .leading, spacing: 8) {
                Label("Couldn't load summary", systemImage: "exclamationmark.triangle")
                    .font(.headline)
                    .foregroundStyle(.red)
                Text(message)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func generate() async {
        do {
            for try await event in SummaryGenerator.summary(for: bucket, in: modelContext) {
                switch event {
                case .cached(let text), .completed(let text):
                    state = .ready(text)
                case .streaming(let text):
                    state = .streaming(text)
                }
            }
        } catch {
            if let summaryError = error as? SummaryError, summaryError == .noAPIKey {
                state = .noKey
            } else {
                state = .error(error.localizedDescription)
            }
        }
    }
}
