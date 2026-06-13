//
//  Bucket.swift
//  Voice diary
//
//  Core responsibility: Shared types for grouping recordings into time buckets.

import Foundation

enum SummaryGrain: String, CaseIterable, Identifiable, Hashable {
    // Ordered broad → narrow so segmented control reads Months | Weeks | Days | Raw.
    case month, week, day, raw

    var id: String { rawValue }

    var label: String {
        switch self {
        case .month: return "Months"
        case .week: return "Weeks"
        case .day: return "Days"
        case .raw: return "Raw"
        }
    }

    /// The Calendar.Component this grain buckets by. `.raw` has no bucketing.
    var calendarComponent: Calendar.Component? {
        switch self {
        case .month: return .month
        case .week: return .weekOfYear
        case .day: return .day
        case .raw: return nil
        }
    }

    /// Max output tokens for the Gemini summary. `.raw` has no summary.
    var maxOutputTokens: Int? {
        switch self {
        case .day: return 200
        case .week: return 350
        case .month: return 500
        case .raw: return nil
        }
    }

    /// The next zoom level when tapping a cell at this grain.
    var zoomedIn: SummaryGrain {
        switch self {
        case .month: return .week
        case .week: return .day
        case .day: return .raw
        case .raw: return .raw
        }
    }
}

struct Bucket: Identifiable, Hashable {
    let id: Date          // bucket start, doubles as unique key
    let start: Date
    let end: Date
    let grain: SummaryGrain
    let recordings: [Recording]

    static func == (lhs: Bucket, rhs: Bucket) -> Bool {
        lhs.id == rhs.id && lhs.grain == rhs.grain
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(grain)
    }

    var title: String {
        let formatter = DateFormatter()
        switch grain {
        case .day:
            formatter.dateStyle = .full
            return formatter.string(from: start)
        case .week:
            formatter.dateFormat = "'Week of' MMM d"
            return formatter.string(from: start)
        case .month:
            formatter.dateFormat = "LLLL yyyy"
            return formatter.string(from: start)
        case .raw:
            return ""
        }
    }

    var countLabel: String {
        recordings.count == 1 ? "1 recording" : "\(recordings.count) recordings"
    }

    /// Stable cache key for the corresponding `Summary` row.
    var key: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        switch grain {
        case .day:
            formatter.dateFormat = "yyyy-MM-dd"
            return "day:\(formatter.string(from: start))"
        case .week:
            let weekOfYear = Calendar.current.component(.weekOfYear, from: start)
            let year = Calendar.current.component(.yearForWeekOfYear, from: start)
            return String(format: "week:%04d-W%02d", year, weekOfYear)
        case .month:
            formatter.dateFormat = "yyyy-MM"
            return "month:\(formatter.string(from: start))"
        case .raw:
            return ""
        }
    }
}

/// Groups recordings into buckets for a given grain. Not valid for `.raw`.
func bucketize(_ recordings: [Recording], by grain: SummaryGrain) -> [Bucket] {
    guard let component = grain.calendarComponent else { return [] }
    let calendar = Calendar.current
    let grouped = Dictionary(grouping: recordings) { recording -> Date in
        calendar.dateInterval(of: component, for: recording.timestamp)?.start
            ?? calendar.startOfDay(for: recording.timestamp)
    }

    return grouped.map { start, items in
        let interval = calendar.dateInterval(of: component, for: start)
        return Bucket(
            id: start,
            start: start,
            end: interval?.end ?? start,
            grain: grain,
            recordings: items.sorted { $0.timestamp > $1.timestamp }
        )
    }
    .sorted { $0.start > $1.start }
}
