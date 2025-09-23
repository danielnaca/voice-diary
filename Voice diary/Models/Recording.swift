//
//  Recording.swift
//  Voice diary
//
//  Core responsibility: Domain model for a voice recording

import Foundation

struct Recording: Identifiable {
    let id: UUID
    let text: String
    let timestamp: Date
    
    init(id: UUID = UUID(), text: String, timestamp: Date = Date()) {
        self.id = id
        self.text = text
        self.timestamp = timestamp
    }
}
