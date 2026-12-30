# AI Contributing Requirements

These rules apply to all AI-assisted changes in this repository.

## Project Overview

A fully native, fully offline SwiftUI iOS app — an EMOM (Every Minute on the Minute) workout timer ported from the Rust/WASM web app in the sister repo. No network dependency at runtime. iOS 17+, bundle ID `com.emomtimer.app`.

## Layout
- `Engine/` owns all state and timing, `Services/` wraps hardware, `Views/` only render.
- `EMOMTimerTests` has no host app. It compiles the `Engine/` files directly and replaces `Services/` with same-named types in `ServiceDoubles.swift`. Add any new engine file to both targets, and mirror any service API change in the doubles.

**Timing model:** wall-clock only — `remaining = intervalDuration - Date().timeIntervalSince(roundStartDate)`. Phase-locked round advance (`roundStartDate += intervalDuration`). No tick accumulation.

## Sister Repository

The web app this iOS app was ported from lives at `https://github.com/jac18281828/emomtimer`. Consult it when working on anything that touches domain behaviour or visual design.

**Tech stack:** Rust → WebAssembly via Yew 0.22 and Trunk. No JavaScript framework.

**Domain model (in `src/lib.rs`):**
- `Timer` — current_time, rounds, current_round, running state
- `Time` — minutes / seconds / tenths-of-seconds (ticks are 100 ms)
- Default workout: 1 minute, 5 rounds

**Visual feedback:** blink states (Red at round end, Green at round start) and a liquid-glass aesthetic (animated gradient, cloud layer, glass card). The iOS port reproduces these natively.

**Sister repo completion gates** (run there, not here, when changing the web app):
```
cargo check
cargo fmt --all -- --check
cargo clippy --all-targets --all-features --no-deps -- -D warnings
cargo test
trunk build --release
```

## Workflow
1. Read every file you plan to change and directly related modules.
2. Summarize current behavior and the invariants that must be preserved.
3. Propose a minimal patch plan (diff and rationale).
4. Obtain user approval before editing code.
5. Affirm all `Completion Gates` are met.

## Code Design
- Prioritize correctness, then idiomatic and reviewable Swift/SwiftUI.
- Prefer clarity over cleverness.
- Write small single-purpose types and functions with clear names.
- Keep `@Observable` classes thin on the view side: views are pure renderers, the engine owns all state.
- `CueLogic` and `TimerPhase`/`ColorCue` are pure and must stay UI-free so they can be unit-tested without a simulator.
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
- `roundStartDate` advances by exactly `intervalDuration` per boundary (phase-lock) — do not set it to `Date()` on round rollover.
- Audio session category is `.playback + .mixWithOthers`: beeps are audible on silent and play alongside the user's music.
- `UIApplication.isIdleTimerDisabled` must be `true` while running and restored to `false` on pause/stop/finish.
- **Background animations must not use `@State` booleans + `withAnimation(.repeatForever)`** — these can be interrupted by SwiftUI re-renders and produce visible jumps. All background motion in `LiquidGlassBackground` is driven by `TimelineView(.animation)` + `sin/cos(t)`, which is mathematically continuous and immune to view updates.
- **No SwiftUI animation on the colour-cue transitions** — the red/green blink is intentionally abrupt (the CSS source has no transition). Adding `animation(...)` fights the 2 Hz on/off rhythm and looks glitchy. Keep `.foregroundColor` changes instantaneous.

## Dependencies and Imports
- Prefer the standard library and system frameworks (SwiftUI, AVFoundation, UIKit, Observation).
- Add external packages only with user approval.
- Declare imports at the top of each file; keep them explicit.
- Respect the iOS 17.0 deployment target: do not use APIs newer than iOS 17 without a version guard.

## Tests
- `CueLogic` and `TimerPhase`/`ColorCue` are pure and should be unit-tested without a simulator.
- `CueLogicTests` defines the colour-cue contract. Red matches `update_blink_state` in the web app's `src/main.rs`. Green deliberately differs: it lights in the first half of each second (tenths 5–9) so that it appears the moment a round begins.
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

3. For UI-visible changes: launch on simulator (`xcrun simctl launch`) or device and verify the golden path:
   - Default 1:00 × 5 starts, counts down, advances through all 5 rounds
   - Green cue fires for first 3 s of rounds 2–5; red cue + countdown beep for last 3 s of every round
   - Boundary beep + haptic fires at each round-to-round transition
   - Screen stays awake while running; idle timer restored on pause/finish
   - Music from another app continues to play under beeps
   - ±1/±15 interval adjustment and ±Rnd work while running and paused
   - Reset returns to 1:00 × 5
   - Portrait and landscape on iPhone and iPad: clean layout, no digit jitter

Do not mark work complete until all applicable gates pass.
