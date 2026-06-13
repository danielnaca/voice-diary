//
//  MockData.swift
//  Voice diary
//
//  Core responsibility: Dev-only seed/reset for SwiftData. Same code path as real
//  recordings — Summaries/Search don't need to know it's mock. Driven by the
//  DEBUG-only Settings buttons.

import Foundation
import SwiftData

enum MockData {
    static let daysBack = 180
    static let entriesPerDay = 5

    @MainActor
    static func reseed(in context: ModelContext) {
        deleteAll(in: context)
        seed(in: context)
    }

    @MainActor
    static func seed(in context: ModelContext) {
        let calendar = Calendar.current
        let now = Date()
        var seq = 0

        for dayOffset in 0..<daysBack {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { continue }
            let startOfDay = calendar.startOfDay(for: day)

            for entry in 0..<entriesPerDay {
                let baseHour = 8 + entry * 3 // 8, 11, 14, 17, 20
                let minute = (seq * 7) % 60
                let totalMinutes = baseHour * 60 + minute
                let timestamp = calendar.date(byAdding: .minute, value: totalMinutes, to: startOfDay) ?? startOfDay

                let text = sampleTranscripts[seq % sampleTranscripts.count]
                let duration = TimeInterval(15 + (seq % 6) * 12) // 15–75s

                let recording = Recording(text: text, timestamp: timestamp, duration: duration)
                context.insert(recording)
                seq += 1
            }
        }

        try? context.save()
    }

    @MainActor
    static func deleteAll(in context: ModelContext) {
        let descriptor = FetchDescriptor<Recording>()
        guard let existing = try? context.fetch(descriptor) else { return }
        for recording in existing {
            context.delete(recording)
        }
        try? context.save()
    }

    @MainActor
    static func clearSummaryCache(in context: ModelContext) -> Int {
        let descriptor = FetchDescriptor<Summary>()
        guard let existing = try? context.fetch(descriptor) else { return 0 }
        for summary in existing {
            context.delete(summary)
        }
        try? context.save()
        return existing.count
    }

    // A varied set of plausible voice-note transcripts with recurring themes
    // (finance, work, ideas, family, fitness, reading, food) so that month/week
    // summaries have actual threads to surface.
    private static let sampleTranscripts: [String] = [
        "Need to check the credit card bill, I think there was a duplicate charge from the streaming service.",
        "Idea: what if the app tagged recordings automatically based on what you talked about? Embeddings could do that.",
        "Reminder to call mum on Sunday — it's her birthday next week and I should plan something.",
        "Coffee, milk, sourdough bread, two avocados, ginger.",
        "Just finished the chapter on monetary policy in that book. Author makes a strong case that the 2008 framing was wrong.",
        "Need to push the deadline on the design review. Two of the senior engineers will be out.",
        "Headache all day. Should drink more water and stop staring at screens after 9pm.",
        "If we restructure the onboarding flow so the model download runs in the background, conversion might go up.",
        "Booked the flights to Lisbon. Should look at apartments near Príncipe Real.",
        "Conversation with Sam at lunch — they're thinking about leaving. Worth offering a path before it's too late.",
        "Mortgage rate locked in. Three percent fixed for five years feels right given where rates are heading.",
        "Picked up a new keyboard. The tactile switches are actually too loud for the office.",
        "Note for self: stop saying yes to meetings before ten in the morning. Mornings are for deep work.",
        "Got the dentist appointment moved to next Tuesday. Need to fast for the cleaning.",
        "Project update: the migration is on track. Backfill done, validation passing.",
        "Watched a great documentary about the Bauhaus. The bit about Walter Gropius was eye-opening.",
        "Pay the council tax direct debit. They sent a reminder this morning.",
        "Idea: voice diary could have a screen that shows your recordings as a calendar heat map.",
        "Long talk with dad. He's adjusting to retirement but says weekdays feel different now.",
        "Quick rant: every onboarding flow asks for permissions before explaining why. Just stop.",
        "Spent thirty minutes debugging a Swift concurrency issue. The data race was in a closure.",
        "Need to reply to the email about the conference talk. They want a confirmation by Friday.",
        "Reading The Power Broker — finally. Almost a thousand pages in and not bored once.",
        "Got the espresso machine fixed. Total cost of ownership is now north of two thousand pounds.",
        "Yoga class was harder than usual. Instructor was covering for someone else.",
        "Reminder: stock options vest next week. Need to update the spreadsheet.",
        "Train was delayed by an hour. Used the time to plan the sprint.",
        "Cooking: tried a new pasta recipe with anchovies and breadcrumbs. Surprisingly good.",
        "Therapy session today. Talked about saying no more often, which is itself ironic.",
        "Saving for the deposit is going slower than I thought. Need to reduce takeaway spend.",
        "The new MacBook arrived. Setup took longer than expected because of Migration Assistant.",
        "Quick note about the team off-site — book the venue in Edinburgh before prices go up.",
        "Bought tickets for the Christmas market. Going with Alex and Sarah.",
        "Spent the evening reading about FluidAudio and Parakeet. The on-device transcription quality is incredible.",
        "Workout split: push pull legs is working better than the full body routine.",
        "Need to write up the technical decisions doc before the new engineer joins.",
        "Spent way too long on the hover state of a button. Sometimes you have to ship it.",
        "Listened to the latest podcast episode. The interview with the AI safety researcher was illuminating.",
        "Idea: monthly summaries should highlight what changed compared to the previous month.",
        "Made shakshuka for breakfast. Kids ate it without complaining, which is a win.",
        "Dentist said I should floss more. Same advice for the last fifteen years.",
        "The weather has been miserable. Three weeks of rain. Mood is suffering.",
        "Started using a focus app. Forty-five minute blocks, no notifications. Genuinely helpful.",
        "Reminder: pick up the dry cleaning by Saturday.",
        "Long meeting with the investors. They want more aggressive growth targets. Pushed back.",
        "Visited the new bookshop in Hackney. Bought three things I didn't need.",
        "Need to update the website copy. The hero section sounds dated.",
        "Got a postcard from grandma. She still writes them every month.",
        "Renewed the gym membership. Locking in a year because the discount is good.",
        "Tried meditation again. Lasted twelve minutes. Better than the last attempt.",
    ]
}
