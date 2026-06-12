//
//  MiniTranscriptionView.swift
//  Voice diary
//
//  Core responsibility: Compact transcription display

import SwiftUI

struct MiniTranscriptionView: View {
    let text: String
    
    var body: some View {
        Text(text.isEmpty ? "No transcription yet" : text)
            .font(.system(size: 10))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(Color.gray.opacity(0.1))
            .cornerRadius(8)
    }
}


