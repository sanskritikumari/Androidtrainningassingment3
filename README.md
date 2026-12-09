# Lifecycle Demo: App & View lifecycles on iOS and Android

Two small apps, one per platform, that **log every app-level and view-level lifecycle callback
in the exact order it executes**. CI drives both apps through the same scenarios on a real
simulator/emulator and records the traces.

📄 **Report with the recorded traces explained:** [REPORT.md](REPORT.md)

| Layer | iOS (`ios/`, Swift + UIKit) | Android (`android/`, Kotlin) |
|---|---|---|
| Process / app | `AppDelegate` + `UIApplication` notifications | `Application` + `ProcessLifecycleOwner` |
| Window / scene | `SceneDelegate` | (the Activity's window) |
| Screen | `UIViewController` (`LoggingViewController`) | `Activity` (`LoggingActivity`) + `Fragment` |
| View | `UIView` (`LifecycleView`) | `View` (`LifecycleView`) |

Both apps show the live log on screen (colour-coded by layer), print it to the console
(`LIFECYCLE …`) and write it to `lifecycle_trace.txt`.

## Scenarios run in CI
**iOS (XCUITest):** cold launch → push ScreenB → pop → page sheet → full-screen modal → rotate →
Home (background) → foreground → terminate.
**Android (instrumented test):** cold launch → background → foreground → rotation (re-create) →
open ScreenB (Activity + Fragment + View) → back → dialog Activity → close → finish.

Recorded timelines are in [`docs/ios-timeline.txt`](docs/ios-timeline.txt) and
[`docs/android-timeline.txt`](docs/android-timeline.txt). Each CI run refreshes the
[`results` branch](../../tree/results).

## Screenshots from the CI runs

**iOS: iPhone simulator**

| Launch (live log) | Pushed Screen B | Page sheet | Full-screen modal |
|---|---|---|---|
| ![](docs/screenshots/ios/01_launch.png) | ![](docs/screenshots/ios/02_screen_b.png) | ![](docs/screenshots/ios/03_sheet.png) | ![](docs/screenshots/ios/04_full_screen.png) |

![Landscape: viewWillTransition and re-layout](docs/screenshots/ios/05_landscape.png)

**Android: Android 10 emulator**

| Launch (live log) | Screen B (Activity + Fragment + View) | Dialog Activity on top | Log after the scenarios |
|---|---|---|---|
| ![](docs/screenshots/android/01_launch.png) | ![](docs/screenshots/android/02_screen_b.png) | ![](docs/screenshots/android/03_dialog.png) | ![](docs/screenshots/android/04_log_screen.png) |

## Run it yourself
**Android:** open `android/` in Android Studio and run, or `cd android && ./gradlew installDebug`.
Run the scenarios with `./gradlew connectedDebugAndroidTest`.

**iOS (on a Mac with Xcode 15+):**
```bash
brew install xcodegen
cd ios && xcodegen generate && open LifecycleDemo.xcodeproj
```
Run on a simulator and watch the log, or press ⌘U to run the scenario test.
