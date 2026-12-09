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

Recorded timelines are pushed to the [`results` branch](../../tree/results)
(`ios-timeline.txt`, `android-timeline.txt`, screenshots).

## Run it yourself
**Android:** open `android/` in Android Studio and run, or `cd android && ./gradlew installDebug`.
Run the scenarios with `./gradlew connectedDebugAndroidTest`.

**iOS (on a Mac with Xcode 15+):**
```bash
brew install xcodegen
cd ios && xcodegen generate && open LifecycleDemo.xcodeproj
```
Run on a simulator and watch the log, or press ⌘U to run the scenario test.
