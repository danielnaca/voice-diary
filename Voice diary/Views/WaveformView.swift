//
//  WaveformView.swift
//  Voice diary
//
//  Core responsibility: Vertical-bar audio level visualization.

import SwiftUI

struct WaveformView: View {
    let levels: [Float]

    var body: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 4
            let barCount = levels.count
            let totalSpacing = spacing * CGFloat(max(0, barCount - 1))
            let barWidth = max(2, (geo.size.width - totalSpacing) / CGFloat(barCount))

            HStack(alignment: .center, spacing: spacing) {
                ForEach(Array(levels.enumerated()), id: \.offset) { _, level in
                    Capsule()
                        .fill(barColor(for: level))
                        .frame(width: barWidth, height: barHeight(for: level, available: geo.size.height))
                        .animation(.linear(duration: 0.08), value: level)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    private func barHeight(for level: Float, available: CGFloat) -> CGFloat {
        let minHeight: CGFloat = 4
        let scaled = CGFloat(level) * available
        return max(minHeight, scaled)
    }

    private func barColor(for level: Float) -> Color {
        if level < 0.2 { return .blue.opacity(0.5) }
        if level < 0.6 { return .blue }
        return .red
    }
}
