//
//  ControlsView.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  "Transport deck" of glass keys — built for a sweaty, glance-and-mash
//  workout context rather than precise form entry.
//
//  Interval steps (−15 −1, +1 +15) flank start · pause · resume (one toggling
//  key). Below them: stop (clear this session) and reset (factory 1:00 × 5).
//
//  Time keys auto-repeat on press-and-hold (scrub feel). Stop and Reset act on
//  release, so a slip can be escaped. Every action gives a haptic tick. The
//  header's round keys share the deck's styling and touch behaviour. Keys reuse
//  the app's liquid-glass styling (Appendix A).
//

import SwiftUI

extension Color {
    static let keyLabel = Color(hex: 0x283f8a)
}

// MARK: - Key tint

private enum KeyTint {
    case neutral, play, stop

    var fill: LinearGradient {
        let colors: [Color]
        switch self {
        case .neutral:
            colors = [
                Color(red: 0.55, green: 0.78, blue: 1.00).opacity(0.28),
                Color(red: 0.35, green: 0.49, blue: 0.92).opacity(0.28),
                Color(red: 0.27, green: 0.18, blue: 0.63).opacity(0.30),
            ]
        case .play:
            colors = [
                Color(red: 0.52, green: 0.90, blue: 0.66).opacity(0.34),
                Color(red: 0.20, green: 0.66, blue: 0.42).opacity(0.40),
            ]
        case .stop:
            colors = [
                Color(red: 1.00, green: 0.72, blue: 0.64).opacity(0.30),
                Color(red: 0.80, green: 0.28, blue: 0.24).opacity(0.36),
            ]
        }
        return LinearGradient(colors: colors,
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var border: Color {
        switch self {
        case .neutral: Color(red: 0.51, green: 0.69, blue: 1.00).opacity(0.35)
        case .play:    Color(red: 0.30, green: 0.78, blue: 0.50).opacity(0.50)
        case .stop:    Color(red: 0.85, green: 0.40, blue: 0.36).opacity(0.45)
        }
    }

    var foreground: Color {
        switch self {
        case .neutral: .keyLabel
        case .play:    Color(red: 0.06, green: 0.36, blue: 0.20)
        case .stop:    Color(red: 0.55, green: 0.15, blue: 0.12)
        }
    }

    var feedbackWeight: SensoryFeedback {
        switch self {
        case .play, .stop: .impact(weight: .medium)
        case .neutral:     .impact(weight: .light)
        }
    }
}

private func keyShape(_ outline: some InsettableShape, tint: KeyTint) -> some View {
    outline
        .fill(tint.fill)
        .overlay(outline.strokeBorder(tint.border, lineWidth: 1))
        .shadow(color: Color(red: 0.14, green: 0.21, blue: 0.55).opacity(0.25),
                radius: 8, x: 0, y: 4)
}

private struct KeyPress<Outline: Shape>: ViewModifier {
    let outline: Outline
    let feedback: SensoryFeedback
    var repeats: Bool = false
    var repeatInterval: Double = 0.12
    var actsOnRelease: Bool = false
    let label: String
    let action: () -> Void

    /// Resets on release and on cancellation. `onEnded` alone misses touches
    /// the system cancels, which would leave a key repeating with no finger on it.
    @GestureState private var pressed = false
    @State private var hasFired = false
    @State private var pulse = 0
    @State private var size = CGSize.zero

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed ? 0.90 : 1.0)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .contentShape(outline)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($pressed) { _, isPressed, _ in isPressed = true }
                    .onChanged { _ in
                        guard !actsOnRelease, !hasFired else { return }
                        hasFired = true
                        fire()
                    }
                    .onEnded { touch in
                        hasFired = false
                        let key = CGRect(origin: .zero, size: size)
                        if actsOnRelease && key.contains(touch.location) { fire() }
                    }
            )
            .onChange(of: pressed) { _, isPressed in
                if !isPressed { hasFired = false }
            }
            .task(id: pressed) {
                guard pressed && repeats else { return }
                try? await Task.sleep(for: .seconds(0.4))   // delay before scrub
                while !Task.isCancelled {
                    fire()
                    try? await Task.sleep(for: .seconds(repeatInterval))
                }
            }
            .sensoryFeedback(feedback, trigger: pulse)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { fire() }
    }

    private func fire() {
        action()
        pulse &+= 1
    }
}

// MARK: - Transport key

private extension EnvironmentValues {
    @Entry var keyScale: CGFloat = 1
}

/// A chunky glass key: an SF Symbol over a small caption, or large text alone.
private struct DeckKey: View {
    var systemImage: String? = nil
    let caption: String
    var tint: KeyTint = .neutral
    var iconSize: CGFloat = 22
    var repeats: Bool = false
    var repeatInterval: Double = 0.12
    var actsOnRelease: Bool = false
    let label: String
    let action: () -> Void

    @Environment(\.keyScale) private var scale

    private let outline = RoundedRectangle(cornerRadius: 12, style: .continuous)

    var body: some View {
        VStack(spacing: 3 * scale) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: iconSize * scale, weight: .semibold))
                    .frame(height: (iconSize + 2) * scale)
                Text(caption)
                    .font(.system(size: 11 * scale, weight: .medium))
            } else {
                Text(caption)
                    .font(.system(size: 22 * scale, weight: .semibold))
            }
        }
        .lineLimit(1)
        .foregroundStyle(tint.foreground)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 11 * scale)
        .background(keyShape(outline, tint: tint))
        .modifier(KeyPress(outline: outline, feedback: tint.feedbackWeight,
                           repeats: repeats, repeatInterval: repeatInterval,
                           actsOnRelease: actsOnRelease,
                           label: label, action: action))
    }
}

struct RoundKey: View {
    let systemImage: String
    let roundsSize: CGFloat
    let label: String
    let action: () -> Void

    var body: some View {
        let diameter = max(44, 1.5 * roundsSize)

        Image(systemName: systemImage)
            .font(.system(size: 0.7 * roundsSize, weight: .semibold))
            .foregroundStyle(KeyTint.neutral.foreground)
            .frame(width: diameter, height: diameter)
            .background(keyShape(Circle(), tint: .neutral))
            .modifier(KeyPress(outline: Circle(), feedback: KeyTint.neutral.feedbackWeight,
                               label: label, action: action))
    }
}

// MARK: - Controls

struct ControlsView: View {
    @Environment(TimerEngine.self) private var engine
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    let scale: CGFloat

    var body: some View {
        VStack(spacing: (verticalSizeClass == .compact ? 8 : 12) * scale) {
            transportStrip
            utilityRow
        }
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.keyScale, scale)
    }

    // MARK: Transport strip (5 keys: −15 −1 ▶/❚❚ +1 +15)

    private var transportStrip: some View {
        HStack(spacing: 5 * scale) {
            DeckKey(caption: "−15", repeats: true, repeatInterval: 0.22,
                    label: "Subtract 15 seconds") { engine.adjustInterval(seconds: -15) }

            DeckKey(caption: "−1", repeats: true, repeatInterval: 0.10,
                    label: "Subtract 1 second") { engine.adjustInterval(seconds: -1) }

            DeckKey(systemImage: engine.isRunning ? "pause.fill" : "play.fill",
                    caption: playCaption, tint: .play, iconSize: 26,
                    label: playCaption) { togglePlay() }

            DeckKey(caption: "+1", repeats: true, repeatInterval: 0.10,
                    label: "Add 1 second") { engine.adjustInterval(seconds: 1) }

            DeckKey(caption: "+15", repeats: true, repeatInterval: 0.22,
                    label: "Add 15 seconds") { engine.adjustInterval(seconds: 15) }
        }
    }

    // MARK: Utility row (stop / reset)

    private var utilityRow: some View {
        HStack(spacing: 10 * scale) {
            DeckKey(systemImage: "stop.fill", caption: "Stop", tint: .stop, iconSize: 18,
                    actsOnRelease: true,
                    label: "Stop and clear this session") { engine.stop() }
                .frame(maxWidth: 120 * scale)

            DeckKey(systemImage: "arrow.counterclockwise", caption: "Reset", iconSize: 18,
                    actsOnRelease: true,
                    label: "Reset to one minute, five rounds") { engine.reset() }
                .frame(maxWidth: 120 * scale)
        }
    }

    private var playCaption: String {
        switch engine.phase {
        case .running: "Pause"
        case .paused:  "Resume"
        case .idle:    "Start"
        }
    }

    private func togglePlay() {
        if engine.isRunning { engine.pause() } else { engine.start() }
    }
}
