//
//  RecordingsListView.swift
//  Voice diary
//
//  Core responsibility: List of transcriptions

import SwiftUI

struct RecordingsListView: View {
    // TODO: Replace with CoreData fetch results
    let recordings: [Recording] = []
    
    var body: some View {
        List {
            ForEach(recordings) { recording in
                HStack {
                    VStack(alignment: .leading) {
                        Text(recording.timestamp, format: .dateTime)
                            .font(.caption)
                        Text(recording.text)
                            .lineLimit(1)
                            .font(.body)
                    }
                    Spacer()
                    Button("View") {
                        // TODO: Navigation
                    }
                }
            }
        }
    }
}
