//
//  TimerEngineTests.swift
//  EMOMTimerTests
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//

import XCTest

final class TimerEngineTests: XCTestCase {
    private var clock = Date(timeIntervalSinceReferenceDate: 0)
    private var engine: TimerEngine!
    private var audio: AudioCuePlayer!
    private var haptics: Haptics!
    private var delayedWork: [() -> Void] = []

    override func setUpWithError() throws {
        engine = TimerEngine(
            now: { [unowned self] in clock },
            runLater: { [unowned self] _, work in delayedWork.append(work) }
        )
        audio = try XCTUnwrap(AudioCuePlayer.latest)
        haptics = try XCTUnwrap(Haptics.latest)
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

    private func runDelayedWork() {
        XCTAssertFalse(delayedWork.isEmpty)
        delayedWork.forEach { $0() }
        delayedWork.removeAll()
    }

    func testAudioIsReleasedAfterFinish() {
        finishSession()
        XCTAssertTrue(audio.isActive)
        runDelayedWork()
        XCTAssertFalse(audio.isActive)
    }

    func testRestartDuringFinishToneKeepsAudio() {
        finishSession()
        let beepsBeforeRestart = audio.audibleBoundaryBeeps
        engine.start()
        runDelayedWork()
        XCTAssertTrue(audio.isActive)

        advance(engine.intervalDuration)
        XCTAssertEqual(audio.audibleBoundaryBeeps, beepsBeforeRestart + 1)
    }

    func testLiveBoundaryBeepsAndTapsOnce() {
        engine.start()
        advance(60.03)
        advance(0.03)
        XCTAssertEqual(audio.audibleBoundaryBeeps, 1)
        XCTAssertEqual(haptics.boundaryTaps, 1)
    }

    func testReturningJustAfterABoundaryStaysSilent() {
        engine.start()
        advance(61)
        XCTAssertEqual(engine.currentRound, 2)
        XCTAssertEqual(audio.audibleBoundaryBeeps, 0)
        XCTAssertEqual(haptics.boundaryTaps, 0)
    }

    func testBoundariesMissedWhileSuspendedStaySilent() {
        engine.start()
        advance(80)
        XCTAssertEqual(engine.currentRound, 2)
        advance(120)
        XCTAssertEqual(engine.currentRound, 4)
        XCTAssertEqual(audio.audibleBoundaryBeeps, 0)
        XCTAssertEqual(haptics.boundaryTaps, 0)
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

    private func lowerToFloor() {
        engine.adjustInterval(seconds: -60)
        XCTAssertEqual(engine.intervalDuration, 1)
    }

    private func assertFifteenSeconds(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(engine.intervalDuration, 15, file: file, line: line)
        XCTAssertEqual(engine.displayRemaining, 15, accuracy: 0.001, file: file, line: line)
    }

    func testFifteenUpFromTheFloorGivesFifteenWhileIdle() {
        lowerToFloor()
        engine.adjustInterval(seconds: 15)
        assertFifteenSeconds()

        engine.start()
        advance(5)
        XCTAssertEqual(engine.displayRemaining, 10, accuracy: 0.001)
    }

    func testFifteenUpFromTheFloorGivesFifteenWhilePaused() {
        lowerToFloor()
        engine.start()
        advance(0.4)
        engine.pause()
        engine.adjustInterval(seconds: 15)
        assertFifteenSeconds()

        engine.start()
        advance(5)
        XCTAssertEqual(engine.displayRemaining, 10, accuracy: 0.001)
    }

    func testFifteenUpFromTheFloorGivesFifteenWhileRunning() {
        lowerToFloor()
        engine.start()
        advance(0.4)
        engine.adjustInterval(seconds: 15)
        assertFifteenSeconds()

        advance(5)
        XCTAssertEqual(engine.displayRemaining, 10, accuracy: 0.001)
    }

    func testOneUpFromTheFloorGivesTwo() {
        lowerToFloor()
        engine.adjustInterval(seconds: 1)
        XCTAssertEqual(engine.intervalDuration, 2)
        XCTAssertEqual(engine.displayRemaining, 2, accuracy: 0.001)
    }

    func testFifteenUpFromAboveTheFloorAddsFifteen() {
        lowerToFloor()
        engine.adjustInterval(seconds: 1)
        engine.adjustInterval(seconds: 15)
        XCTAssertEqual(engine.intervalDuration, 17)
        XCTAssertEqual(engine.displayRemaining, 17, accuracy: 0.001)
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
