//
//  ServiceDoubles.swift
//  EMOMTimerTests
//
//  Copyright (c) 2025 John Cairns. All rights reserved.
//  Licensed under BSD-3-Clause License
//
//  Stand-ins for the hardware services. This target compiles TimerEngine.swift
//  directly but not Services/, so the engine binds to these types instead.
//

final class AudioCuePlayer {
    /// The most recently created player, so a test can inspect its engine's audio.
    private(set) static var latest: AudioCuePlayer?

    private(set) var isActive = false
    private(set) var audibleBoundaryBeeps = 0
    var onRecoveryNeeded: (() -> Void)?

    init() { Self.latest = self }

    func activate() { isActive = true }
    func deactivate() { isActive = false }
    func loseOutput() { isActive = false }
    func playCountdownBeep() {}
    func playBoundaryBeep() { if isActive { audibleBoundaryBeeps += 1 } }
    func playFinishTone() {}
}

struct Haptics {
    func prepare() {}
    func fireBoundary() {}
    func fireTick() {}
}

struct ScreenWake {
    func enable() {}
    func disable() {}
}
