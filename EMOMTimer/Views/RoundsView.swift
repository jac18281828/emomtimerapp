//
//  RoundsView.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  Rounds row: "current/total" on the left, configured interval M:SS on the
//  right, with a hairline bottom divider — mirroring .roundsDisplay in CSS.
//

import SwiftUI

struct RoundsView: View {
    @Environment(TimerEngine.self) private var engine

    let size: CGFloat
    let dividerGap: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("\(engine.currentRound)/\(engine.rounds)")
                Spacer()
                Text(engine.intervalString)
            }
            .font(.system(size: size).monospacedDigit())
            .padding(.bottom, dividerGap)

            // Hairline divider: rgba(255,255,255,0.2)
            Rectangle()
                .fill(Color.white.opacity(0.2))
                .frame(height: 1)
        }
    }
}
