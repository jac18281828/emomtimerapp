//
//  ContentView.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  Single screen: full-bleed liquid-glass background with a centred glass
//  card containing the header, timer display and controls. The header holds the
//  title, the round count, the interval and the About button, on one line when
//  the vertical size class is compact.
//

import SwiftUI

struct ContentView: View {
    @Environment(TimerEngine.self) private var engine
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @State private var showsAbout = false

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
            // LiquidGlassBackground is used here as a full-bleed background;
            // .ignoresSafeArea() on the background lets it extend under the
            // status bar and home indicator while the content stack stays inset.
            .background {
                LiquidGlassBackground(moves: metrics.backgroundMoves)
                    .ignoresSafeArea()
            }
        }
        .sheet(isPresented: $showsAbout) {
            AboutView()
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
                header(metrics, compact: compact, spacingScale: spacingScale)
                    .padding(.bottom, compact ? 0 : 14 * spacingScale)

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

    private func header(_ metrics: LayoutMetrics, compact: Bool,
                        spacingScale: CGFloat) -> some View {
        let title = Text("EMOM")
            .font(.system(size: metrics.titleSize, weight: .semibold))
        let rounds = RoundsView(size: metrics.roundsSize)
        let interval = Text(engine.intervalString)
            .font(.system(size: metrics.roundsSize, weight: .regular).monospacedDigit())
        let about = AboutButton(size: metrics.titleSize) { showsAbout = true }

        return VStack(spacing: 0) {
            Group {
                if compact {
                    HStack(spacing: 0) {
                        title
                        Spacer(minLength: 8)
                        rounds
                        Spacer(minLength: 8)
                        interval
                        about
                    }
                } else {
                    VStack(spacing: 10 * spacingScale) {
                        HStack(spacing: 0) {
                            title
                            Spacer(minLength: 8)
                            about
                        }
                        HStack(spacing: 0) {
                            rounds
                            Spacer(minLength: 8)
                            interval
                        }
                    }
                }
            }
            .padding(.bottom, compact ? 0 : 12 * spacingScale)

            // Hairline divider: rgba(255,255,255,0.2)
            Rectangle()
                .fill(Color.white.opacity(0.2))
                .frame(height: 1)
        }
    }
}
