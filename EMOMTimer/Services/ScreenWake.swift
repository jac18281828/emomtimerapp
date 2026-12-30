//
//  ScreenWake.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//

import UIKit

struct ScreenWake {
    func enable() {
        UIApplication.shared.isIdleTimerDisabled = true
    }

    func disable() {
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
