//
//  LayoutMetrics.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  Sizes for a window of a given width and height in points, following the
//  web app's style.css.
//

import CoreGraphics

struct LayoutMetrics {
    static let cardMaxWidth: CGFloat = 1200

    let timerSize: CGFloat
    let titleSize: CGFloat
    let roundsSize: CGFloat
    let keyScale: CGFloat
    let cardMinHeight: CGFloat

    init(width: CGFloat, height: CGFloat) {
        if width > height {
            timerSize  = Self.clamp(96, 0.24 * height, 256)
            titleSize  = Self.clamp(20, 0.03 * height, 32)
            roundsSize = Self.clamp(20, 0.03 * height, 32)
        } else if width <= 480 {
            timerSize  = Self.clamp(48, 0.24 * width, 112)
            titleSize  = Self.clamp(24, 0.06 * width, 32)
            roundsSize = Self.clamp(24, 0.06 * width, 32)
        } else {
            timerSize  = Self.clamp(48, 0.25 * width, 192)
            titleSize  = Self.clamp(20, 0.025 * width, 40)
            roundsSize = Self.clamp(20, 0.05 * width, 40)
        }
        keyScale = Self.clamp(1, timerSize / 96, 1.6)
        cardMinHeight = min(width, height) > 480 ? min(600, 0.75 * height) : 0
    }

    private static func clamp(_ low: CGFloat, _ value: CGFloat, _ high: CGFloat) -> CGFloat {
        min(max(value, low), high)
    }
}
