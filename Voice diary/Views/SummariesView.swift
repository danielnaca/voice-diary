//
//  SummariesView.swift
//  Voice diary
//
//  Core responsibility: One morphing list, four zoom levels (Months / Weeks /
//  Days / Raw). Tap a cell to zoom in one level; the segmented control at the
//  bottom jumps to any level. Scroll position is preserved across zooms via a
//  shared anchor date, so switching zoom keeps you on the same point in time.

import SwiftData
import SwiftUI

struct SummariesView: View {
    @Query(sort: \Recording.timestamp, order: .reverse) private var recordings: [Recording]

    @State private var grain: SummaryGrain = .day
    @State private var anchorDate: Date = Date()
    @State private var visibleId: Date?
    @State private var inspectedBucket: Bucket?

    var body: some View {
        NavigationStack {
            Group {
                if recordings.isEmpty {
                    ContentUnavailableView(
                        "No recordings yet",
                        systemImage: "calendar",
                        description: Text("Record something on the Transcribe tab — it'll show up here grouped by day, week, or month.")
                    )
                } else {
                    list
                }
            }
            .navigationTitle("Summaries")
            .safeAreaInset(edge: .bottom) {
                grainPicker
            }
            .sheet(item: $inspectedBucket) { bucket in
                SummaryDetailSheet(bucket: bucket)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
        .onChange(of: visibleId) { _, new in
            if let new { anchorDate = new }
        }
        .onChange(of: grain) { _, newGrain in
            recomputeVisibleId(for: newGrain)
        }
    }

    // MARK: - List

    @ViewBuilder
    private var list: some View {
        if grain == .raw {
            rawList
        } else {
            bucketList
        }
    }

    private var bucketList: some View {
        let buckets = bucketize(recordings, by: grain)
        return List {
            ForEach(buckets) { bucket in
                BucketRow(bucket: bucket, onInfoTap: { inspectedBucket = bucket })
                    .contentShape(Rectangle())
                    .onTapGesture { zoomIn(to: bucket) }
                    .id(bucket.start)
            }
        }
        .listStyle(.plain)
        .scrollPosition(id: $visibleId)
    }

    private var rawList: some View {
        List {
            ForEach(recordings, id: \.timestamp) { recording in
                RecordingFlatRow(recording: recording)
                    .id(recording.timestamp)
            }
        }
        .listStyle(.plain)
        .scrollPosition(id: $visibleId)
    }

    private var grainPicker: some View {
        Picker("Zoom level", selection: $grain) {
            ForEach(SummaryGrain.allCases) { g in
                Text(g.label).tag(g)
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    // MARK: - Zoom logic

    private func zoomIn(to bucket: Bucket) {
        guard bucket.grain != .raw else { return }
        anchorDate = bucket.start
        grain = bucket.grain.zoomedIn
        // recomputeVisibleId will fire from onChange(of: grain)
    }

    private func recomputeVisibleId(for grain: SummaryGrain) {
        let calendar = Calendar.current
        switch grain {
        case .month, .week, .day:
            guard let component = grain.calendarComponent,
                  let interval = calendar.dateInterval(of: component, for: anchorDate)
            else { return }
            visibleId = interval.start

        case .raw:
            // Snap to the first recording on/after the start of the anchor's day;
            // fall back to the closest recording overall.
            let dayStart = calendar.startOfDay(for: anchorDate)
            let sortedAsc = recordings.sorted { $0.timestamp < $1.timestamp }
            let onOrAfter = sortedAsc.first { $0.timestamp >= dayStart }
            let closest = recordings.min {
                abs($0.timestamp.timeIntervalSince(anchorDate)) <
                abs($1.timestamp.timeIntervalSince(anchorDate))
            }
            visibleId = (onOrAfter ?? closest)?.timestamp
        }
    }
}

// MARK: - Bucket row (lazy-streamed summary)

struct BucketRow: View {
    let bucket: Bucket
    var onInfoTap: (() -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @State private var state: SummaryState = .pending

    enum SummaryState: Equatable {
        case pending
        case streaming(String)
        case ready(String)
        case noKey
        case error(String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(bucket.title)
                    .font(.headline)
                Spacer()
                Text(bucket.countLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let onInfoTap {
                    Button(action: onInfoTap) {
                        Image(systemName: "info.circle")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Read full summary")
                }
            }
            summaryView
                .padding(.top, 2)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .task(id: bucket.id) {
            await generate()
        }
    }

    @ViewBuilder
    private var summaryView: some View {
        switch state {
        case .pending:
            Text("Preparing…")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
                .italic()
                .frame(maxWidth: .infinity, alignment: .leading)
        case .streaming(let text):
            Text(text.isEmpty ? "Writing…" : text)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        case .ready(let text):
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        case .noKey:
            HStack(spacing: 6) {
                Image(systemName: "key.fill")
                Text("Add a Gemini key in Settings to enable summaries")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        case .error(let message):
            Text(message)
                .font(.caption)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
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

// MARK: - Raw transcript row

private struct RecordingFlatRow: View {
    let recording: Recording

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Self.formatter.string(from: recording.timestamp))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            Text(recording.text)
                .font(.body)
        }
        .padding(.vertical, 2)
    }
}
