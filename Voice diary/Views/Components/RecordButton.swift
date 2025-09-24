//
//  RecordButton.swift
//  Voice diary
//
//  Core responsibility: Floating record button

import SwiftUI

struct RecordButton: View {
    @Binding var isRecording: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(isRecording ? "Stop Recording" : "Start Recording")
                .foregroundColor(.white)
                .padding()
                .background(isRecording ? Color.red : Color.blue)
                .cornerRadius(8)
        }
        .shadow(radius: 3)
    }
}
