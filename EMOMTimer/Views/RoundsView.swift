//
//  RoundsView.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  "current/total" between the keys that change the number of rounds.
//

import SwiftUI

struct RoundsView: View {
    @Environment(TimerEngine.self) private var engine

    let size: CGFloat

    var body: some View {
        HStack(spacing: 8) {
            RoundKey(systemImage: "minus", roundsSize: size,
                     label: "One fewer round") { engine.adjustRounds(-1) }

            Text("\(engine.currentRound)/\(engine.rounds)")
                .font(.system(size: size, weight: .regular).monospacedDigit())
                .fixedSize()

            RoundKey(systemImage: "plus", roundsSize: size,
                     label: "One more round") { engine.adjustRounds(1) }
        }
    }
}
