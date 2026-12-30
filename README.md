# EMOM Timer

EMOM Timer paces your Every Minute on the Minute workouts. Start a set on each
beep, then rest until the next.

## Setting a workout

The default workout is five one-minute rounds. Change the interval or the number
of rounds at any time, even mid-workout, and the app remembers your settings.
**Stop** ends the workout; **Reset** restores the default.

## Following the cues

The last three seconds of each round beep and blink red. A higher beep starts
the next round, which blinks green. The beeps play over your music, even in
silent mode.

Keep the app on screen while you train. In the background it keeps time but
makes no sound.

## Privacy

The app collects no data and never uses the network.

## Building

You need Xcode and a device or simulator running iOS 17 or later. Open
`EMOMTimer.xcodeproj` and press ⌘R. To run on your own device, first choose
your team under Signing & Capabilities.

To run the tests:

```sh
xcodebuild -project EMOMTimer.xcodeproj -scheme EMOMTimer \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Contributors and coding agents should read [AGENTS.md](AGENTS.md) first.

## Credits

This is a native port of the
[EMOM Timer web app](https://github.com/jac18281828/emomtimer).

## License

BSD 3-Clause. See [LICENSE](LICENSE).
