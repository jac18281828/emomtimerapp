//
//  TimerEngineTests.swift
//  EMOMTimerTests
//
//  Copyright (c) 2025 John Cairns. All rights reserved.
//  Licensed under BSD-3-Clause License
//

import XCTest

final class TimerEngineTests: XCTestCase {
    private var clock = Date(timeIntervalSinceReferenceDate: 0)
    private var engine: TimerEngine!
    private var audio: AudioCuePlayer!

    override func setUpWithError() throws {
        engine = TimerEngine(now: { [unowned self] in clock })
        audio = try XCTUnwrap(AudioCuePlayer.latest)
        engine.reset()
    }

    override func tearDown() {
        engine.reset()
        engine = nil
    }

    private func advance(_ seconds: TimeInterval) {
        clock.addTimeInterval(seconds)
        engine.processFrame()
    }

    private func finishSession() {
        engine.start()
        for _ in 1...engine.rounds { advance(engine.intervalDuration) }
        XCTAssertEqual(engine.phase, .idle)
    }

    func testAudioIsReleasedAfterFinish() {
        finishSession()
        engine.releaseAudioAfterFinish()
        XCTAssertFalse(audio.isActive)
    }

    func testRestartDuringFinishToneKeepsAudio() {
        finishSession()
        let beepsBeforeRestart = audio.audibleBoundaryBeeps
        engine.start()
        engine.releaseAudioAfterFinish()
        XCTAssertTrue(audio.isActive)

        advance(engine.intervalDuration)
        XCTAssertEqual(audio.audibleBoundaryBeeps, beepsBeforeRestart + 1)
    }

    func testLiveBoundaryBeepsOnce() {
        engine.start()
        advance(60.03)
        advance(0.03)
        XCTAssertEqual(audio.audibleBoundaryBeeps, 1)
    }

    func testBoundariesMissedWhileSuspendedStaySilent() {
        engine.start()
        advance(80)
        XCTAssertEqual(engine.currentRound, 2)
        advance(120)
        XCTAssertEqual(engine.currentRound, 4)
        XCTAssertEqual(audio.audibleBoundaryBeeps, 0)
    }

    func testRepeatedRoundBeepsAfterRoundsAreLoweredAndRaised() {
        engine.start()
        advance(60)
        advance(60)
        XCTAssertEqual(engine.currentRound, 3)
        engine.adjustRounds(-3)
        XCTAssertEqual(engine.currentRound, 2)
        engine.adjustRounds(3)

        advance(60)
        XCTAssertEqual(engine.currentRound, 3)
        XCTAssertEqual(audio.audibleBoundaryBeeps, 3)
    }

    func testRoundsAdvanceInPhaseWithTheStart() {
        engine.start()
        advance(60.25)
        XCTAssertEqual(engine.currentRound, 2)
        XCTAssertEqual(engine.displayRemaining, 59.75, accuracy: 0.001)
    }

    func testLostOutputIsRecoveredWhileRunning() {
        engine.start()
        audio.loseOutput()
        audio.onRecoveryNeeded?()
        XCTAssertTrue(audio.isActive)

        advance(engine.intervalDuration)
        XCTAssertEqual(audio.audibleBoundaryBeeps, 1)
    }

    func testRecoveryLeavesAudioInactiveWhilePaused() {
        engine.start()
        engine.pause()
        audio.loseOutput()
        audio.onRecoveryNeeded?()
        XCTAssertFalse(audio.isActive)
    }

    func testRecoveryLeavesAudioInactiveWhileIdle() {
        audio.loseOutput()
        audio.onRecoveryNeeded?()
        XCTAssertFalse(audio.isActive)
    }

    func testResumeRestoresLostOutput() {
        engine.start()
        engine.pause()
        audio.loseOutput()
        engine.start()
        XCTAssertTrue(audio.isActive)

        advance(engine.intervalDuration)
        XCTAssertEqual(audio.audibleBoundaryBeeps, 1)
    }

    func testRecoveryHandlerDoesNotRetainTheEngine() {
        weak var discarded: TimerEngine?
        do {
            let other = TimerEngine()
            discarded = other
        }
        XCTAssertNil(discarded)
    }

    func testPauseClearsRedCueUntilResume() {
        engine.start()
        advance(57.8)
        XCTAssertEqual(engine.colorCue, .red)

        engine.pause()
        XCTAssertEqual(engine.colorCue, .none)
        engine.start()
        XCTAssertEqual(engine.colorCue, .red)
    }

    func testPauseClearsGreenCueUntilResume() {
        engine.start()
        advance(61.25)
        XCTAssertEqual(engine.colorCue, .green)

        engine.pause()
        XCTAssertEqual(engine.colorCue, .none)
        engine.start()
        XCTAssertEqual(engine.colorCue, .green)
    }
}
