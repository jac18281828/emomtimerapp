//
//  LayoutMetricsTests.swift
//  EMOMTimerTests
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  Pins the size table for landscape, narrow portrait and wide portrait windows.
//

import XCTest

final class LayoutMetricsTests: XCTestCase {
    private func assertSizes(_ width: CGFloat, _ height: CGFloat,
                             timer: CGFloat, title: CGFloat, rounds: CGFloat,
                             file: StaticString = #filePath, line: UInt = #line) {
        let metrics = LayoutMetrics(width: width, height: height)
        XCTAssertEqual(metrics.timerSize, timer, accuracy: 0.001, "timer", file: file, line: line)
        XCTAssertEqual(metrics.titleSize, title, accuracy: 0.001, "title", file: file, line: line)
        XCTAssertEqual(metrics.roundsSize, rounds, accuracy: 0.001, "rounds", file: file, line: line)
    }

    private func keyScale(_ width: CGFloat, _ height: CGFloat) -> CGFloat {
        LayoutMetrics(width: width, height: height).keyScale
    }

    private func cardMinHeight(_ width: CGFloat, _ height: CGFloat) -> CGFloat {
        LayoutMetrics(width: width, height: height).cardMinHeight
    }

    private func backgroundMoves(_ width: CGFloat, _ height: CGFloat) -> Bool {
        LayoutMetrics(width: width, height: height).backgroundMoves
    }

    func testLandscape() {
        assertSizes(500, 280, timer: 96, title: 20, rounds: 20)
        assertSizes(800, 375, timer: 120, title: 20, rounds: 20)
        assertSizes(1200, 800, timer: 256, title: 24, rounds: 24)
        assertSizes(1900, 1200, timer: 336, title: 32, rounds: 32)
    }

    func testNearSquareLandscapeFollowsTheWidth() {
        assertSizes(800, 790, timer: 200, title: 23.7, rounds: 23.7)
    }

    func testNarrowPortrait() {
        assertSizes(180, 600, timer: 48, title: 24, rounds: 24)
        assertSizes(440, 900, timer: 105.6, title: 26.4, rounds: 26.4)
        assertSizes(470, 900, timer: 112, title: 28.2, rounds: 28.2)
    }

    func testWidePortrait() {
        assertSizes(600, 900, timer: 150, title: 30, rounds: 30)
        assertSizes(1000, 1400, timer: 250, title: 40, rounds: 40)
        assertSizes(1200, 1400, timer: 288, title: 40, rounds: 40)
    }

    func testWidthOf480IsNarrow() {
        assertSizes(480, 900, timer: 112, title: 28.8, rounds: 28.8)
        assertSizes(481, 900, timer: 120.25, title: 24.05, rounds: 24.05)
    }

    func testSquareWindowIsPortrait() {
        assertSizes(600, 600, timer: 150, title: 30, rounds: 30)
        assertSizes(601, 600, timer: 150.25, title: 20, rounds: 20)
    }

    func testKeyScaleStaysBetweenItsLimits() {
        XCTAssertEqual(keyScale(375, 647), 1, accuracy: 0.001)
        XCTAssertEqual(keyScale(1000, 500), 1.25, accuracy: 0.001)
        XCTAssertEqual(keyScale(1032, 1300), 1.6, accuracy: 0.001)
    }

    func testKeyScaleDoesNotFollowTheLargerDigits() {
        XCTAssertEqual(keyScale(470, 900), 112.0 / 96, accuracy: 0.001)
        XCTAssertEqual(keyScale(540, 900), 135.0 / 96, accuracy: 0.001)
        XCTAssertEqual(keyScale(800, 440), 1.1, accuracy: 0.001)
        XCTAssertEqual(keyScale(1200, 800), 1.6, accuracy: 0.001)
    }

    func testBackgroundMovesOnlyWithBothSidesAbove480() {
        XCTAssertFalse(backgroundMoves(480, 900))
        XCTAssertTrue(backgroundMoves(481, 700))
        XCTAssertFalse(backgroundMoves(900, 480))
        XCTAssertTrue(backgroundMoves(900, 481))
    }

    func testCardMinHeightNeedsBothSidesAbove480() {
        XCTAssertEqual(cardMinHeight(480, 900), 0)
        XCTAssertEqual(cardMinHeight(481, 700), 525, accuracy: 0.001)
        XCTAssertEqual(cardMinHeight(900, 480), 0)
        XCTAssertEqual(cardMinHeight(900, 481), 360.75, accuracy: 0.001)
    }

    func testCardMinHeightStopsAt600() {
        XCTAssertEqual(cardMinHeight(1032, 1300), 600, accuracy: 0.001)
    }

    func testCardMaxWidth() {
        XCTAssertEqual(LayoutMetrics.cardMaxWidth, 1200)
    }
}
