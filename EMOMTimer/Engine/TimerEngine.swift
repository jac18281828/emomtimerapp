//
//  TimerEngine.swift
//  EMOMTimer
//
//  Copyright (c) 2023-2026 John Cairns
//  Licensed under BSD-3-Clause License
//
//  Wall-clock–based EMOM timer engine.
//
//  Timing model: instead of accumulating ticks (like the Rust/WASM source's
//  CountdownTimer which fought browser throttling), all time is derived from
//  now() — the system clock is the single source of truth.
//
//    elapsed   = now().timeIntervalSince(roundStartDate)
//    remaining = intervalDuration - elapsed
//
//  Round rollover: advance roundStartDate by exactly one intervalDuration
//  (phase-lock) so boundaries stay phase-aligned to the original start,
//  preventing cumulative drift across many rounds.
//

import Foundation
import Observation

@Observable
final class TimerEngine {

    // MARK: - Config (persisted across launches)

    private(set) var intervalDuration: Double  // seconds; default 60
    private(set) var rounds: Int               // default 5

    // MARK: - Runtime (observable — drive UI updates)

    private(set) var phase: TimerPhase = .idle
    private(set) var currentRound: Int = 1
    /// Updated at ~30 Hz when running; frozen when paused/idle.
    private(set) var displayRemaining: Double

    // MARK: - Private wall-clock state

    private var roundStartDate: Date = .now
    private var pausedRemaining: Double

    /// Supplies the current time; tests substitute a controlled clock.
    private let now: () -> Date

    /// Runs work after a delay in seconds; tests run it when they choose.
    private let runLater: (TimeInterval, @escaping () -> Void) -> Void

    // MARK: - Services

    private let audio      = AudioCuePlayer()
    private let haptics    = Haptics()
    private let screenWake = ScreenWake()

    // MARK: - Effect-firing guards (prevent double-firing)

    private var lastBeepR: Int = -1            // last r value for which a countdown beep fired
    private var firedFinish = false
    // Mirrors clear_blink_state() from the Rust source: set to true by any
    // interval/round adjustment, cleared on the next processFrame tick.
    // Prevents the colour cue from persisting across a button press even if
    // the newly-computed values happen to still land in a blink zone.
    private var blinkSuppressed = false

    // MARK: - Frame timer

    private var frameTimer: Timer?

    // MARK: - Persistence keys

    private static let intervalKey = "emom.intervalDuration"
    private static let roundsKey   = "emom.rounds"

    /// Floor for the configured interval. The Rust source clamped at 0, but
    /// press-and-hold on the −15/−1 keys makes 0 trivially reachable, and a
    /// 0-second interval makes a started session cascade through every round
    /// in a single frame. 1 s is the smallest value that keeps the timer sane.
    private static let minInterval = 1.0

    /// How recently a round must have begun for its beep and haptic to fire.
    /// Spans several 30 Hz frames, yet is too short for a late cue to mislead.
    private static let boundaryCueWindow = 0.25

    // MARK: - Init

    init(
        now: @escaping () -> Date = { Date() },
        runLater: @escaping (TimeInterval, @escaping () -> Void) -> Void = { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }
    ) {
        self.now = now
        self.runLater = runLater

        // Resolve persisted values into locals first so we can initialize all
        // stored properties before any self-access (Swift init rules).
        let stored = UserDefaults.standard.double(forKey: Self.intervalKey)
        let interval = stored > 0 ? stored : 60.0

        let storedRounds = UserDefaults.standard.integer(forKey: Self.roundsKey)

        intervalDuration = interval
        rounds           = storedRounds > 0 ? storedRounds : 5
        pausedRemaining  = interval
        displayRemaining = interval

        audio.onRecoveryNeeded = { [weak self] in
            guard let self, phase == .running else { return }
            audio.activate()
        }
    }

    // MARK: - Public intents

    func start() {
        switch phase {
        case .running:
            return

        case .paused:
            // Resume: reanchor the wall-clock so remaining = pausedRemaining
            roundStartDate = now().addingTimeInterval(-(intervalDuration - pausedRemaining))
            phase = .running
            audio.activate()
            screenWake.enable()
            startFrameTimer()

        case .idle:
            // Fresh start (or restart after last round finished)
            if currentRound >= rounds { currentRound = 1 }
            roundStartDate = now()
            resetEffectTracking()
            phase = .running
            audio.activate()
            haptics.prepare()
            screenWake.enable()
            startFrameTimer()
        }
    }

    func pause() {
        guard phase == .running else { return }
        pausedRemaining = displayRemaining
        phase = .paused
        stopFrameTimer()
        screenWake.disable()
    }

    func reset() {
        stopFrameTimer()
        phase = .idle
        currentRound = 1
        intervalDuration = 60.0
        rounds = 5
        pausedRemaining  = 60.0
        displayRemaining = 60.0
        resetEffectTracking()
        blinkSuppressed = false
        screenWake.disable()
        audio.deactivate()
        UserDefaults.standard.set(intervalDuration, forKey: Self.intervalKey)
        UserDefaults.standard.set(rounds,           forKey: Self.roundsKey)
    }

    /// Stop and clear the current session — return to round 1 at the full
    /// interval — while keeping the configured interval and round count.
    /// Distinct from reset(), which restores the factory defaults (1:00 × 5).
    func stop() {
        stopFrameTimer()
        phase = .idle
        currentRound = 1
        pausedRemaining  = intervalDuration
        displayRemaining = intervalDuration
        resetEffectTracking()
        blinkSuppressed = false
        screenWake.disable()
        audio.deactivate()
    }

    /// ±1 or ±15 second adjustment to the interval, mirroring adjust_time_by_seconds.
    ///
    /// Both the config interval and the in-progress remaining shift by delta,
    /// with remaining clamped to [0, newIntervalDuration].
    ///
    /// The floor stands for zero, so +15 from it sets both to 15 seconds.
    ///
    /// Wall-clock translation: remaining is not stored — it is derived from
    /// roundStartDate. To shift remaining by delta, move roundStartDate back
    /// by delta (adding time to remaining) or forward (subtracting).
    func adjustInterval(seconds delta: Int) {
        let stepsUpFromFloor = delta == 15 && intervalDuration == Self.minInterval
        let newInterval  = stepsUpFromFloor
            ? Double(delta)
            : max(Self.minInterval, intervalDuration + Double(delta))
        let currentRemaining: Double

        switch phase {
        case .running:
            currentRemaining = max(0, displayRemaining)
        case .paused:
            currentRemaining = pausedRemaining
        case .idle:
            // Idle: display == interval; both update together.
            intervalDuration = newInterval
            pausedRemaining  = newInterval
            displayRemaining = newInterval
            UserDefaults.standard.set(intervalDuration, forKey: Self.intervalKey)
            return
        }

        let newRemaining = min(max(currentRemaining + Double(delta), 0), newInterval)
        intervalDuration = newInterval

        switch phase {
        case .running:
            // Shift the wall-clock anchor so that the derived remaining equals newRemaining.
            roundStartDate = now().addingTimeInterval(-(newInterval - newRemaining))
            displayRemaining = newRemaining
        case .paused:
            pausedRemaining  = newRemaining
            displayRemaining = newRemaining
        case .idle:
            break  // handled above
        }

        UserDefaults.standard.set(intervalDuration, forKey: Self.intervalKey)
        blinkSuppressed = true  // clear_blink_state: visual reset after any adjustment
    }

    /// ±1 round; decrement clamps at 1 and clamps currentRound down if needed.
    func adjustRounds(_ delta: Int) {
        rounds = max(1, rounds + delta)
        if currentRound > rounds { currentRound = rounds }
        UserDefaults.standard.set(rounds, forKey: Self.roundsKey)
        blinkSuppressed = true  // clear_blink_state
    }

    /// Called when the app returns to foreground — restarts the frame timer
    /// and re-establishes the audio session.  The engine self-corrects because
    /// all time is derived from the unchanged roundStartDate.
    func handleForeground() {
        guard phase == .running else { return }
        audio.activate()
        startFrameTimer()
    }

    // MARK: - Computed display helpers

    var isRunning: Bool { phase == .running }

    var displayString: String {
        let (r, t) = CueLogic.decompose(remaining: displayRemaining)
        let m = r / 60
        let s = r % 60
        return "\(m):\(String(format: "%02d", s)).\(t)"
    }

    var intervalString: String {
        let s = Int(max(0, intervalDuration))
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }

    var colorCue: ColorCue {
        guard phase == .running, !blinkSuppressed else { return .none }
        let (r, t) = CueLogic.decompose(remaining: displayRemaining)
        let R = Int(intervalDuration.rounded())
        return CueLogic.colorCue(R: R, r: r, t: t, round: currentRound)
    }

    // MARK: - Frame timer

    private func startFrameTimer() {
        frameTimer?.invalidate()
        // Use Timer(timeInterval:repeats:block:) + manual add to avoid the
        // scheduledTimer double-add issue (scheduledTimer adds to .default;
        // we add to .common which also covers .default and .tracking).
        let t = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.processFrame()
        }
        RunLoop.main.add(t, forMode: .common)
        frameTimer = t
    }

    private func stopFrameTimer() {
        frameTimer?.invalidate()
        frameTimer = nil
    }

    func processFrame() {
        guard phase == .running else { return }
        blinkSuppressed = false   // clear_blink_state: one tick after an adjustment

        let frameDate = now()
        var r = intervalDuration - frameDate.timeIntervalSince(roundStartDate)

        // Advance through any round boundaries that have passed.
        // Phase-lock: move anchor by exactly one intervalDuration per boundary
        // so that boundaries stay aligned to the original start time.
        var crossedBoundary = false
        while r <= 0 {
            guard currentRound < rounds else {
                finishSession()
                return
            }
            roundStartDate = roundStartDate.addingTimeInterval(intervalDuration)
            currentRound  += 1
            r              = intervalDuration - frameDate.timeIntervalSince(roundStartDate)
            crossedBoundary = true
        }

        displayRemaining = r

        // The cue means "go now", so a round that began while the app was
        // suspended stays silent.
        if crossedBoundary {
            lastBeepR = -1  // reset countdown tracking for new round
            if frameDate.timeIntervalSince(roundStartDate) < Self.boundaryCueWindow {
                audio.playBoundaryBeep()
                haptics.fireBoundary()
            }
        }

        // Last-3-second countdown beeps — once per whole second, gated on R > 7.
        // Also gated on tVal <= 4 (same half-second window as the red cue) so the
        // beep fires in sync with the colour change, not 0.5 s before it.
        let R    = Int(intervalDuration.rounded())
        let (rVal, tVal) = CueLogic.decompose(remaining: r)
        if R > 7 && rVal > 0 && rVal <= CueLogic.blinkCount && tVal <= 4 && rVal != lastBeepR {
            audio.playCountdownBeep()
            haptics.fireTick()
            lastBeepR = rVal
        } else if rVal > CueLogic.blinkCount {
            lastBeepR = -1
        }
    }

    private func finishSession() {
        phase            = .idle
        displayRemaining = intervalDuration
        // currentRound stays at rounds — shows N/N until Start is pressed
        stopFrameTimer()
        screenWake.disable()
        if !firedFinish {
            audio.playFinishTone()
            firedFinish = true
        }
        // Deactivate audio after the finish tone has time to play.
        runLater(0.5) { [weak self] in
            self?.releaseAudioAfterFinish()
        }
    }

    /// A new session may start while the finish tone is still playing; it owns
    /// the audio session from then on, so only an idle engine releases it.
    private func releaseAudioAfterFinish() {
        guard phase == .idle else { return }
        audio.deactivate()
    }

    private func resetEffectTracking() {
        lastBeepR             = -1
        firedFinish           = false
    }
}
