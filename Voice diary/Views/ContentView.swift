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
                    MiniTranscriptionView(text: viewModel.transcribedText)
                        .padding(.horizontal)
                    
                    // Tab View
                    TabView(selection: $selectedTab) {
                        RecordingsListView(recordings: .init(
                            get: { viewModel.recordings },
                            set: { viewModel.recordings = $0 }
                        ))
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
                RecordButton(
                    isRecording: .init(
                        get: { viewModel.isRecording || viewModel.isInitializing },
                        set: { _ in
                            Task {
                                await viewModel.toggleRecording()
                            }
                        }
                    ),
                    action: {
                        Task {
                            await viewModel.toggleRecording()
                        }
                    },
                    title: viewModel.buttonTitle
                )
                .disabled(viewModel.isInitializing)
                .padding(.bottom, 30)
            }
        }
    }
}