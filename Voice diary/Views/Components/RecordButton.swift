//
//  RecordButton.swift
//  Voice diary
//
//  Core responsibility: Floating record button

import SwiftUI

struct RecordButton: View {
    @Binding var isRecording: Bool
    let action: () -> Void
    let title: String
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .foregroundColor(.white)
                .padding()
                .background(isRecording ? Color.red : Color.blue)
                .cornerRadius(8)
        }
        .shadow(radius: 3)
        .padding(.bottom, 20) // Move up by 20px
    }
}
