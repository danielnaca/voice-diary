//
//  StatusView.swift
//  Voice diary
//
//  Core responsibility: Debug logs display

import SwiftUI

struct StatusView: View {
    @ObservedObject var viewModel: TranscriptionViewModel
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                ForEach(viewModel.logs, id: \.self) { log in
                    Text(log)
                        .font(.system(.footnote, design: .monospaced))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.black.opacity(0.05))
        .cornerRadius(8)
    }
}


