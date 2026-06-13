//
//  ContentView.swift
//  Voice diary
//
//  Core responsibility: Top-level tab container.

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            TranscribeView()
                .tabItem { Label("Transcribe", systemImage: "mic.fill") }

            SummariesView()
                .tabItem { Label("Summaries", systemImage: "calendar") }

            SearchView()
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
        }
    }
}

private struct SearchView: View {
    var body: some View {
        ContentUnavailableView(
            "Search",
            systemImage: "magnifyingglass",
            description: Text("Coming soon.")
        )
    }
}
