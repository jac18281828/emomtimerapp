//
//  LiquidGlassBackground.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  Native reproduction of the web app's liquid-glass aesthetic (Appendix A).
//  Palette, cloud geometry, and animation durations match the CSS source.
//
//  Animation strategy: all motion is derived from wall-clock time via sin/cos
//  inside a TimelineView, and a still background has none. There are no @State
//  booleans and no withAnimation calls, which means there are no reversal
//  points, no restart artifacts, and no interaction with SwiftUI's view-update
//  cycle — the animation is mathematically guaranteed to be smooth and
//  continuous at all times.
//

import SwiftUI

// MARK: - Hex colour convenience (used across Views)

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8)  & 0xFF) / 255
        let b = Double(hex         & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

private struct Cloud {
    let center: UnitPoint
    let radii: CGSize
    let core: Double
    let mid: Double
    let sway: CGSize
}

private struct CloudLayer {
    let clouds: [Cloud]
    let movingBlur: CGFloat
    let period: Double
    let lift: Double
    let reach: CGSize

    static let near = CloudLayer(
        clouds: [
            Cloud(center: UnitPoint(x: 0.2, y: 0.3), radii: CGSize(width: 1400, height: 200),
                  core: 0.58, mid: 0.27, sway: CGSize(width: 1, height: 1)),
            Cloud(center: UnitPoint(x: 0.8, y: 0.2), radii: CGSize(width: 1200, height: 180),
                  core: 0.53, mid: 0.22, sway: CGSize(width: 0.8, height: -1)),
            Cloud(center: UnitPoint(x: 0.4, y: 0.7), radii: CGSize(width: 1600, height: 220),
                  core: 0.62, mid: 0.32, sway: CGSize(width: 1.2, height: 0.6)),
        ],
        movingBlur: 22, period: 30, lift: 0.71, reach: CGSize(width: 0.02, height: 0.01))

    static let far = CloudLayer(
        clouds: [
            Cloud(center: UnitPoint(x: 0.6, y: 0.4), radii: CGSize(width: 1500, height: 190),
                  core: 0.56, mid: 0.25, sway: CGSize(width: 1, height: 1)),
            Cloud(center: UnitPoint(x: 0.3, y: 0.8), radii: CGSize(width: 1300, height: 210),
                  core: 0.60, mid: 0.30, sway: CGSize(width: -1, height: -1)),
            Cloud(center: UnitPoint(x: 0.9, y: 0.7), radii: CGSize(width: 1800, height: 240),
                  core: 0.50, mid: 0.21, sway: CGSize(width: 0.7, height: 0.8)),
        ],
        movingBlur: 26, period: -40, lift: 0.50, reach: CGSize(width: 0.015, height: 0.012))

    func drift(at time: Double, in window: CGSize) -> CGSize {
        let phase = time / period * .pi * 2
        return CGSize(width: CGFloat(sin(phase)) * window.width * reach.width,
                      height: CGFloat(cos(phase * lift)) * window.height * reach.height)
    }
}

private struct CloudSheet: View {
    let layer: CloudLayer
    let window: CGSize
    let time: Double?

    private static let stillBlur: CGFloat = 18

    var body: some View {
        let moves = time != nil
        let blur = moves ? layer.movingBlur : Self.stillBlur
        let drift = time.map { layer.drift(at: $0, in: window) } ?? .zero
        let overhang = 3 * blur

        ZStack {
            ForEach(layer.clouds.indices, id: \.self) { index in
                let cloud = layer.clouds[index]
                EllipticalGradient(
                    stops: [
                        .init(color: .white.opacity(cloud.core), location: 0),
                        .init(color: .white.opacity(cloud.mid), location: 0.4),
                        .init(color: .white.opacity(0), location: 0.7),
                    ],
                    center: .center
                )
                .frame(width: 2 * cloud.radii.width, height: 2 * cloud.radii.height)
                .position(
                    x: overhang + cloud.center.x * window.width + drift.width * cloud.sway.width,
                    y: overhang + cloud.center.y * window.height + drift.height * cloud.sway.height
                )
            }
        }
        .frame(width: window.width + 2 * overhang, height: window.height + 2 * overhang)
        .clipped()
        .blur(radius: blur)
        .frame(width: window.width, height: window.height)
        .mask {
            if moves {
                EllipticalGradient(
                    stops: [
                        .init(color: .black, location: 0.4),
                        .init(color: .clear, location: 1),
                    ],
                    center: .center,
                    endRadiusFraction: 1
                )
            } else {
                Rectangle()
            }
        }
        .opacity(moves ? 1 : 0.6)
    }
}

// MARK: - Background

struct LiquidGlassBackground: View {
    let moves: Bool

    private let gradientColors: [Color] = [
        Color(hex: 0x667eea),
        Color(hex: 0x764ba2),
        Color(hex: 0xf093fb),
    ]

    var body: some View {
        GeometryReader { window in
            if moves {
                TimelineView(.animation) { context in
                    sky(window: window.size,
                        time: context.date.timeIntervalSinceReferenceDate)
                }
            } else {
                sky(window: window.size, time: nil)
            }
        }
    }

    private func sky(window: CGSize, time: Double?) -> some View {
        ZStack {
            gradientLayer(time: time)
            CloudSheet(layer: .near, window: window, time: time)
            CloudSheet(layer: .far, window: window, time: time)
        }
    }

    // CSS gradient-shift: 15 s cycle.
    // The angle swings ±20° around 135° (range 115°–155°) so it is always
    // clearly diagonal and never approaches vertical or horizontal — the
    // region that caused the earlier colour-inversion artifact.
    //
    // CSS angle convention (clockwise from "to top"):
    //   direction vector in SwiftUI y-down space = (sin θ, −cos θ)
    // startPoint / endPoint are placed 0.75 units from centre; values
    // outside [0,1] are legal for UnitPoint and let the gradient reach
    // beyond the view edges exactly like CSS background-size: 400%.
    private func gradientLayer(time: Double?) -> some View {
        let swing = time.map { 20.0 * sin($0 / 15.0 * .pi * 2) } ?? 0
        let θ     = (135.0 + swing) * .pi / 180.0
        let dx    = CGFloat(sin(θ))
        let dy    = CGFloat(-cos(θ))
        let s: CGFloat = 0.75
        // Mild hue shift (±15°, 11 s period) layered on top of the angle
        // animation so the colours gently drift without dominating or flipping.
        // Different period from the angle (15 s) creates organic combined motion.
        let hue   = time.map { 15 * sin($0 / 11.0 * .pi * 2) } ?? 0

        return LinearGradient(
            colors: gradientColors,
            startPoint: UnitPoint(x: 0.5 - dx * s, y: 0.5 - dy * s),
            endPoint:   UnitPoint(x: 0.5 + dx * s, y: 0.5 + dy * s)
        )
        .hueRotation(.degrees(hue))
    }
}

// MARK: - Glass card

/// Frosted glass card replicating the #background CSS element.
///   fill:   rgba(255,255,255,0.12) + backdrop-filter blur(20px) saturate(160%)
///   border: 1px rgba(255,255,255,0.25)
///   shadow: 0 8px 32px rgba(31,38,135,0.37)
struct GlassCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                    )
                    .shadow(
                        color: Color(hex: 0x1f2687).opacity(0.37),
                        radius: 16, x: 0, y: 8
                    )
            )
    }
}
