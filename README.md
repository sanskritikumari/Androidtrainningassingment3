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

**Part 2: which method does which job.** Every lifecycle method also performs its real job, shown
as a purple `↳ JOB` line under the callback:
- build the UI once in `viewDidLoad` / `onCreateView`
- restore a draft, and refresh a visit counter in `viewWillAppear` / `onStart`
- size-based layout in `viewDidLayoutSubviews` / `onSizeChanged`
- start a stopwatch in `viewDidAppear` / `onResume`, and stop it and save the draft in
  `viewWillDisappear` / `onPause`
- save data in `sceneDidEnterBackground` / `ON_STOP`, and clean up in `deinit` / `onDestroyView`

The tests verify each job runs in the right callback, and that the data survives a real kill and
relaunch. See [REPORT.md §8](REPORT.md).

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

| Launch (live log) | Screen B, visit 1 | Visit 2: draft restored | After kill + relaunch: visit 3 |
|---|---|---|---|
| ![](docs/screenshots/ios/01_launch.png) | ![](docs/screenshots/ios/02_screen_b.png) | ![](docs/screenshots/ios/02b_screen_b_restored.png) | ![](docs/screenshots/ios/07_after_relaunch.png) |

| Page sheet | Full-screen modal |
|---|---|
| ![](docs/screenshots/ios/03_sheet.png) | ![](docs/screenshots/ios/04_full_screen.png) |

![Landscape: viewWillTransition and re-layout](docs/screenshots/ios/05_landscape.png)

**Android: Android 10 emulator**

| Launch (live log) | Screen B, visit 1 | Visit 2: draft restored | Dialog Activity on top | Log with JOB lines |
|---|---|---|---|---|
| ![](docs/screenshots/android/01_launch.png) | ![](docs/screenshots/android/02_screen_b.png) | ![](docs/screenshots/android/02b_screen_b_restored.png) | ![](docs/screenshots/android/03_dialog.png) | ![](docs/screenshots/android/04_log_screen.png) |

## Run it yourself
**Android:** open `android/` in Android Studio and run, or `cd android && ./gradlew installDebug`.
Run the scenarios with `./gradlew connectedDebugAndroidTest`.

**iOS (on a Mac with Xcode 15+):**
```bash
brew install xcodegen
cd ios && xcodegen generate && open LifecycleDemo.xcodeproj
```
Run on a simulator and watch the log, or press ⌘U to run the scenario test.
