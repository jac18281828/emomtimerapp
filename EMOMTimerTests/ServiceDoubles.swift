//
//  ServiceDoubles.swift
//  EMOMTimerTests
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  Stand-ins for the hardware services. This target compiles TimerEngine.swift
//  directly but not Services/, so the engine binds to these types instead.
//

final class AudioCuePlayer {
    /// The most recently created instance, so a test can inspect its engine's.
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

final class Haptics {
    private(set) static var latest: Haptics?

    private(set) var boundaryTaps = 0

    init() { Self.latest = self }

    func prepare() {}
    func fireBoundary() { boundaryTaps += 1 }
    func fireTick() {}
}

struct ScreenWake {
    func enable() {}
    func disable() {}
}
