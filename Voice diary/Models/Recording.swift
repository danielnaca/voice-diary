// 
//  Recording.swift
//  Voice diary
//
//  Core responsibility: Data model for a voice recording
//

import Foundation

struct Recording: Identifiable {
    let id: UUID
    let text: String
    let timestamp: Date
    
    init(text: String, timestamp: Date = Date()) {
        self.id = UUID()
        self.text = text
        self.timestamp = timestamp
    }
}