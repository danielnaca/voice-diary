//
//  ContentView.swift
//  Voice diary
//
//  Core responsibility: Main app layout

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = TranscriptionViewModel()
    @State private var selectedTab = 2  // Start on Status tab
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    // Header
                    Text("Voice Diary")
                        .font(.title)
                        .padding(.top)
                    
                    // Mini transcription
                    if !viewModel.isInitializing {
                        MiniTranscriptionView(text: viewModel.transcribedText)
                            .padding(.horizontal)
                    }
                    
                    // Tab View
                    TabView(selection: $selectedTab) {
                        RecordingsListView()
                            .tabItem {
                                Label("List", systemImage: "list.bullet")
                            }
                            .tag(0)
                        
                        SummaryView()
                            .tabItem {
                                Label("Summary", systemImage: "chart.bar")
                            }
                            .tag(1)
                        
                        StatusView(viewModel: viewModel)
                            .tabItem {
                                Label("Status", systemImage: "info.circle")
                            }
                            .tag(2)
                    }
                }
                
                // Floating record button
                if !viewModel.isInitializing {
                    RecordButton(isRecording: .init(
                        get: { viewModel.isRecording },
                        set: { _ in
                            Task {
                                await viewModel.toggleRecording()
                            }
                        }
                    )) {
                        Task {
                            await viewModel.toggleRecording()
                        }
                    }
                    .padding(.bottom, 30)
                }
            }
            .task {
                await viewModel.initialize()
            }
        }
    }
}