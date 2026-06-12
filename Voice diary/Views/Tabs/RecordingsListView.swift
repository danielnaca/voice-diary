//
//  RecordingsListView.swift
//  Voice diary
//
//  Core responsibility: Displays list of recorded transcriptions
//

import SwiftUI

struct RecordingsListView: View {
    @Binding var recordings: [Recording]
    
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
    
    var body: some View {
        List {
            ForEach(recordings) { recording in
                VStack(alignment: .leading, spacing: 8) {
                    Text(dateFormatter.string(from: recording.timestamp))
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text(recording.text)
                        .lineLimit(2)
                        .font(.body)
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(PlainListStyle())
    }
}