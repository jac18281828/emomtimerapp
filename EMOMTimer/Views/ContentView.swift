//
//  ContentView.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  Single screen: full-bleed liquid-glass background with a centred glass
//  card containing the EMOM title, rounds row, timer display, and controls.
//  Layout adapts between portrait (vertical stack) and landscape (compact).
//

import SwiftUI

struct ContentView: View {
    @Environment(TimerEngine.self) private var engine
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        GeometryReader { window in
            let metrics = LayoutMetrics(width: window.size.width,
                                        height: window.size.height)
            // Outer VStack fills the safe-area-inset content area.
            // The background extends behind safe areas via .ignoresSafeArea().
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                card(metrics)
                    .frame(maxWidth: LayoutMetrics.cardMaxWidth)
                    .padding(.horizontal, 12)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 8)
        }
        // LiquidGlassBackground is used here as a full-bleed background;
        // .ignoresSafeArea() on the background lets it extend under the
        // status bar and home indicator while the content stack stays inset.
        .background {
            LiquidGlassBackground()
                .ignoresSafeArea()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                engine.handleForeground()
            }
        }
    }

    private func card(_ metrics: LayoutMetrics) -> some View {
        let compact = verticalSizeClass == .compact
        let spacingScale = compact ? 1 : metrics.keyScale

        return GlassCard {
            VStack(alignment: .leading, spacing: 0) {
                // "EMOM" title — left-aligned portrait, centred landscape
                Text("EMOM")
                    .font(.system(size: metrics.titleSize, weight: .semibold))
                    .frame(maxWidth: .infinity,
                           alignment: compact ? .center : .leading)
                    .padding(.bottom, compact ? 6 : 10 * spacingScale)

                RoundsView(size: metrics.roundsSize, dividerGap: 12 * spacingScale)
                    .padding(.bottom, compact ? 6 : 14 * spacingScale)

                TimerDisplayView(size: metrics.timerSize)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, compact ? 2 : 6 * spacingScale)

                ControlsView(scale: metrics.keyScale)
                    .frame(maxWidth: .infinity)   // fills card width so VStack(.center) centres rows
                    .padding(.top, compact ? 4 : 8 * spacingScale)
            }
            .padding(compact ? 10 : 20 * spacingScale)
            .frame(maxWidth: .infinity, minHeight: metrics.cardMinHeight)
        }
    }
}
