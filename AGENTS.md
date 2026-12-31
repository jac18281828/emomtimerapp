# AI Contributing Requirements

These rules apply to all AI-assisted changes in this repository.

## Project Overview

A fully native, fully offline SwiftUI iOS app — an EMOM (Every Minute on the Minute) workout timer ported from the Rust/WASM web app in the sister repo. No network dependency at runtime. iOS 17+, bundle ID `com.emomtimer.app`.

## Layout
- `Engine/` owns all state and timing, `Services/` wraps hardware, `Views/` only render.
- `EMOMTimerTests` has no host app. It compiles the `Engine/` files and `LayoutMetrics.swift` directly and replaces `Services/` with same-named types in `ServiceDoubles.swift`. Add any new engine file to both targets, and mirror any service API change in the doubles.
- `project.pbxproj` lists every file by hand. A new file does not compile until it is added there.

## Sister Repository

The web app this iOS app was ported from lives at `https://github.com/jac18281828/emomtimer`. Consult it when working on anything that touches domain behaviour or visual design.

The iOS app differs from it deliberately. Do not "fix" these to match:
- Green lights in the first half of each second (tenths 5–9), not the second, so that it appears the moment a round begins.
- The interval stops at 1 s, not 0.
- Interval and rounds persist across launches.
- Stop ends the session but keeps the configuration; Reset restores 1:00 × 5.
- Beeps, haptics and screen-wake exist only here.
- The title is always leading, the digits use the system font and pulse twice a second, the round keys sit beside the round count, and +15 from the one-second floor gives 0:15.

## Workflow
1. Read every file you plan to change and directly related modules.
2. Summarize current behavior and the invariants that must be preserved.
3. Propose a minimal patch plan (diff and rationale).
4. Obtain user approval before editing code.
5. Affirm all `Completion Gates` are met.

## Code Design
- Prioritize correctness, then idiomatic and reviewable Swift/SwiftUI.
- Keep `@Observable` classes thin on the view side: views are pure renderers, the engine owns all state.
- `CueLogic` and `TimerPhase`/`ColorCue` are pure and must not import SwiftUI or UIKit.
- Prefer decomposition over accretion: extract helpers as behaviour grows.
- Keep diffs focused; avoid idiosyncratic churn.
- Write comments that explain enduring intent or constraints, not editorial commentary.

## Naming
- Naming must be semantic.
- Do not encode type or structural primitives in names.
- Avoid namespace prefixes or suffixes.

## Key Invariants
- `TimerEngine.processFrame()` must never fire audio or haptics for round boundaries skipped while the app was in the background. The boundary cue means "go now": fire it only when the current round began within `boundaryCueWindow`. Do not infer this from the number of boundaries crossed, because one missed round looks the same as one live round.
- `CueLogic.colorCue(R:r:t:round:)` is the single source of truth for colour cues. Do not replicate its logic elsewhere.
- All engine time comes from `now()`, never `Date()` or a tick count, so that tests can control the clock.
- `roundStartDate` advances by exactly `intervalDuration` per boundary (phase-lock). Do not set it to `now()` on round rollover.
- Audio session category is `.playback + .mixWithOthers`: beeps are audible on silent and play alongside the user's music.
- `AudioCuePlayer` reports lost output through `onRecoveryNeeded`, `TimerEngine` recovers only while running, and after an engine stop the player needs `stop()` before `play()`.
- `AudioCuePlayer` does all its audio work in order on one serial queue, because `setActive` can block, and drops a cue that waits longer than 0.25 seconds.
- `UIApplication.isIdleTimerDisabled` must be `true` while running and restored to `false` on pause/stop/finish.
- Sizes come from `LayoutMetrics`, which follows the web app's `style.css`, apart from all digits and the iPad title, and measures the window rather than the device.
- The app is locked to light because the digits are black.
- The background moves only when `LayoutMetrics.backgroundMoves` is true, to spare a phone's battery.
- **Background animations must not use `@State` booleans + `withAnimation(.repeatForever)`** — these can be interrupted by SwiftUI re-renders and produce visible jumps. All background motion in `LiquidGlassBackground` is driven by `TimelineView(.animation)` + `sin/cos(t)`, which is mathematically continuous and immune to view updates.
- **No SwiftUI animation on the colour-cue transitions** — the red/green blink is intentionally abrupt (the CSS source has no transition). Adding `animation(...)` fights the 2 Hz on/off rhythm and looks glitchy. Keep `.foregroundColor` changes instantaneous.

## Dependencies and Imports
- Prefer the standard library and system frameworks (SwiftUI, AVFoundation, UIKit, Observation).
- Add external packages only with user approval.
- Update `PrivacyInfo.xcprivacy` before collecting any data or adopting an API for which Apple requires a declared reason.
- Respect the iOS 17.0 deployment target: do not use APIs newer than iOS 17 without a version guard.

## Tests
- `CueLogic` and `TimerPhase`/`ColorCue` are pure; test them without launching the app.
- `CueLogicTests` defines the colour-cue contract. Red matches `update_blink_state` in the web app's `src/main.rs`. Green deliberately differs (see Sister Repository).
- Unit tests must be hermetic: no network, no real AVAudioEngine, no real UIApplication, no wall-clock dependencies.
- Add or update tests for every behaviour change.

## Completion Gates

Before marking work complete, run and report:

1. Compile check (no signing required):
   ```
   xcodebuild -project EMOMTimer.xcodeproj -target EMOMTimer \
     -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build
   ```
   For device builds with a provisioned team: `xcodebuild -scheme EMOMTimer -destination 'generic/platform=iOS' build`

2. Tests:
   ```
   xcodebuild -project EMOMTimer.xcodeproj -scheme EMOMTimer \
     -destination 'platform=iOS Simulator,id=<UDID>' test
   ```

3. For UI-visible changes, on an iPhone and an iPad simulator:
   - Default 1:00 × 5 starts, counts down and advances through all 5 rounds
   - Green cue blinks for the first 3 s of rounds 2–5; red cue for the last 3 s of every round
   - ±1/±15, and − and + beside the round count, work while running and paused
   - Reset returns to 1:00 × 5
   - Portrait and landscape: clean layout, no digit jitter

4. For audio, haptic or screen-wake changes, on a physical device. A simulator cannot prove these, so report them as unchecked if no device is available:
   - Countdown beep on each of the last 3 s; boundary beep and haptic at the start of every round after the first
   - Music from another app continues under the beeps
   - Screen stays awake while running; idle timer restored on pause/finish

Do not mark work complete until all applicable gates pass.
