# Project Report: App and View Lifecycles on iOS and Android

**Assignment:** Understand the App and View life cycle by executing each state of the app and view delegates.
**Platforms:** iOS 15+ (Swift, UIKit) and Android 7.0+ (Kotlin)
**Repository:** https://github.com/sanskritikumari/Androidtrainningassingment3
**Date:** December 2026

---

## 1. Abstract

This project studies lifecycles **by running them, not just reading about them**. Two small
apps, one for iOS and one for Android, log every app-level and view-level lifecycle callback at
the moment it executes. An automated UI test then drives each app through the same real-world
scenarios on a real simulator/emulator in GitHub Actions: cold launch, navigating to a second
screen and back, showing a modal, rotating, going to the background, returning, and termination.
The resulting **recorded traces** (`docs/ios-timeline.txt`, `docs/android-timeline.txt`) are the
evidence this report is built on. Every sequence quoted below happened in a real run.

## 2. Objectives

1. Implement **every** callback of the app delegate, scene delegate, view controller and view
   on iOS, and of the Application, Activity, Fragment and View on Android.
2. Trigger each lifecycle state deliberately and record the exact execution order.
3. Explain each transition and the rules it shows (what is called once, what repeats, what is
   *not* called).
4. Compare the iOS and Android models side by side.

## 3. What was built

| Layer | iOS class (file) | Android class (file) |
|---|---|---|
| Process / app | `AppDelegate` + `UIApplication` notifications (`AppDelegate.swift`) | `LifecycleApp : Application` + `ProcessLifecycleOwner` (`LifecycleApp.kt`) |
| Window / scene | `SceneDelegate` (`SceneDelegate.swift`) | — (each Activity owns its window) |
| Screen | `LoggingViewController` → `ScreenA`, `ScreenB`, `Modal(sheet)`, `Modal(fullScreen)` (`LoggingViewController.swift`, `Screens.swift`) | `LoggingActivity` → `MainActivity`, `ScreenBActivity`, `DialogActivity` (`LoggingActivity.kt` …) |
| Sub-screen | — | `LifecycleFragment` (`LifecycleFragment.kt`) |
| View | `LifecycleView : UIView` (`LifecycleView.swift`) | `LifecycleView : View` (`LifecycleView.kt`) |
| Logger | `LifecycleLog` (`LifecycleLog.swift`) | `LifecycleLog` (`LifecycleLog.kt`) |
| Scenario driver | XCUITest `LifecycleUITests` | Instrumented test `LifecycleScenarioTest` |

**How logging works.** Each override logs **on entry**, before calling `super`, so the trace
shows the true call order, including nesting (Android Fragment callbacks run inside the
Activity's `super.onStart()` etc.). Entries are shown live on screen (colour-coded by layer),
printed to the console (`LIFECYCLE …`) and written to `lifecycle_trace.txt`. Layout and draw
callbacks fire many times per frame, so only the **first** one per appearance/attach cycle is
logged.

**How the scenarios run.** GitHub Actions boots an **iPhone simulator** (macOS runner, Xcode,
XcodeGen) and an **Android 10 emulator** (Ubuntu runner, KVM). The UI tests perform each step and
mark it. For iOS, the test's step markers and the app's trace are merged by timestamp
(`tools/merge_traces.py`). Results are published to the `results` branch and copied into `docs/`.

## 4. iOS lifecycle

### 4.1 State model

```
APP (process)            not running ──launch──▶ running ──kill──▶ not running
SCENE (UI window)        unattached → foregroundInactive ⇄ foregroundActive
                                   ↘ background → (suspended) → unattached
VIEW CONTROLLER          init → loadView → viewDidLoad (once)
                         → viewWillAppear → viewIsAppearing → viewWill/DidLayoutSubviews → viewDidAppear
                         → viewWillDisappear → viewDidDisappear  (repeatable)  → deinit
UIVIEW                   init → willMove(toSuperview) → didMoveToSuperview → willMove(toWindow)
                         → didMoveToWindow → layoutSubviews → draw … reverse … → deinit
```

### 4.2 Recorded sequences (from `docs/ios-timeline.txt`)

**Step 1: Cold launch**

1. `AppDelegate init`
2. `application(_:willFinishLaunchingWithOptions:)` (state = **background**)
3. `application(_:didFinishLaunchingWithOptions:)` (state = background)
4. `application(_:configurationForConnecting:options:)`, where the app chooses the scene configuration
5. `scene(_:willConnectTo:options:)` (activationState = **unattached**); the window and root VC are created here
6. `ScreenA init` → `willMove(toParent: UINavigationController)`
7. `sceneWillEnterForeground` → `UIApplication.willEnterForegroundNotification`
8. `ScreenA loadView` → `viewDidLoad` → `viewWillAppear` → `viewIsAppearing` → `viewWillLayoutSubviews` → `viewDidLayoutSubviews`
9. `sceneDidBecomeActive` (activationState = **foregroundActive**) → `didBecomeActiveNotification`
10. `ScreenA viewDidAppear` → `didMove(toParent:)`

*Findings:* launch callbacks run while the app is still in the **background** state. The view is
loaded lazily, only when the window first needs it (after `willEnterForeground`).
`viewDidAppear` comes **after** the scene becomes active. The four classic
`applicationDidBecomeActive / WillResignActive / DidEnterBackground / WillEnterForeground` methods
are implemented but **never called anywhere in the trace**, because the app uses a
SceneDelegate. Only the app-wide *notifications* still fire.

**Step 2: Push ScreenB (UINavigationController)**

`ScreenB init` → `willMove(toParent:)` → `loadView` → `viewDidLoad` → `LifecycleView init(frame:)`
→ `willMove(toSuperview:)` → `didMoveToSuperview` → **`ScreenA viewWillDisappear`** →
**`ScreenB viewWillAppear`** → `LifecycleView willMove(toWindow:)` → `didMoveToWindow` →
`ScreenB viewIsAppearing` → `viewWill/DidLayoutSubviews` → `LifecycleView layoutSubviews` →
`draw(_:)` → **`ScreenA viewDidDisappear`** → **`ScreenB viewDidAppear`** → `ScreenB didMove(toParent:)`

*Findings:* the "will" pair (A disappears, B appears) runs together **before** the animation, and
the "did" pair runs **after** it, about 0.5 s later. A view joins its superview inside
`viewDidLoad`, but joins the **window** only during the appearance transition. `draw(_:)` comes
after `layoutSubviews`, once the size is known.

**Step 3: Pop back (Back button)**

`ScreenB willMove(toParent: nil)` → `ScreenB viewWillDisappear` → `ScreenA viewWillAppear` →
`viewIsAppearing` → layout → `LifecycleView willMove(toWindow: nil)` → `didMoveToWindow (off screen)`
→ `ScreenB viewDidDisappear` → `ScreenB didMove(toParent: nil)` → `ScreenA viewDidAppear` →
**`ScreenB deinit`** → `LifecycleView willMove(toSuperview: nil)` → `didMoveToSuperview` →
**`LifecycleView deinit`**

*Findings:* `viewDidLoad` is **not** called again for ScreenA, because its view stayed in memory.
The popped controller is **deallocated** (`deinit`), and its subviews are released after it.

**Steps 4–7: Page sheet vs full-screen modal**

| | Page sheet (`.pageSheet`) | Full screen (`.fullScreen`) |
|---|---|---|
| Presenting | Modal: init → loadView → viewDidLoad → viewWillAppear → … → viewDidAppear | **ScreenA viewWillDisappear** → Modal appears → Modal viewDidAppear → **ScreenA viewDidDisappear** |
| Dismissing | Modal viewWillDisappear → viewDidDisappear → deinit | Modal viewWillDisappear → **ScreenA viewWillAppear … viewDidAppear** → Modal viewDidDisappear → deinit |

*Finding:* with a **page sheet, ScreenA receives no disappear/appear callbacks at all**, because
it stays visible behind the sheet. Code that refreshes data in `viewWillAppear` will therefore
**not** run when a sheet closes. This is a common real-world bug, and the trace shows exactly why.

**Steps 8–9: Rotation**

`ScreenA viewWillTransition(to: 874×402)` → `viewWillLayoutSubviews` → `viewDidLayoutSubviews
(bounds = 874×402)` → `SceneDelegate windowScene(_:didUpdate:…)` (portrait → landscape), and the
reverse when rotating back.

*Finding:* rotation is **not** a re-creation on iOS. The same controller just receives a size
transition and a new layout pass. No `viewDidLoad` or appear/disappear calls happen.

**Step 10: Home (background)**

`sceneWillResignActive` → `willResignActiveNotification` → `sceneDidEnterBackground` →
`didEnterBackgroundNotification`

**Step 11: Return (foreground)**

`sceneWillEnterForeground` → `willEnterForegroundNotification` → `sceneDidBecomeActive` →
`didBecomeActiveNotification`

*Finding:* going to the background and back produces **scene/app callbacks only**. ScreenA gets
**no** `viewWillDisappear` / `viewWillAppear`, because view-controller appearance is about the view
hierarchy, not app state.

**Step 12: Termination**

The test kills the app (`app.terminate()`). **No callback is logged**: `applicationWillTerminate`
and `sceneDidDisconnect` do not run when the process is killed. Apps must therefore save state
in `sceneDidEnterBackground`, never rely on termination callbacks.

> The trace also shows `windowScene(_:didUpdate:interfaceOrientation:traitCollection:)` firing
> several times with "portrait → portrait". It reports *any* trait or geometry update (for
> example, the snapshot taken for the app switcher), not only orientation changes.

## 5. Android lifecycle

### 5.1 State model

```
APPLICATION      <init> → attachBaseContext → onCreate → … (process killed, no callback)
PROCESS (app)    ProcessLifecycleOwner: ON_CREATE → ON_START (foreground) → ON_RESUME
                 → ON_PAUSE → ON_STOP (background)        [~700 ms debounce]
ACTIVITY         onCreate → onStart → (onRestoreInstanceState) → onResume  [RESUMED]
                 → onPause → onStop → (onSaveInstanceState) → onDestroy
                 onStop → onRestart → onStart → onResume
FRAGMENT         onAttach → onCreate → onCreateView → onViewCreated → onViewStateRestored
                 → onStart → onResume → onPause → onStop → onDestroyView → onDestroy → onDetach
VIEW             <init> → onAttachedToWindow → onWindowVisibilityChanged → onMeasure
                 → onSizeChanged → onLayout → onDraw → … → onDetachedFromWindow
```

### 5.2 Recorded sequences (from `docs/android-timeline.txt`)

**Process start** (before the test even begins): `Application <init>` → `attachBaseContext` →
`onCreate` → `ProcessLifecycleOwner ON_CREATE`.

**Step 1: Cold launch**

`MainActivity onCreate (savedInstanceState = null)` → `onStart` → `ProcessLifecycleOwner ON_START
(app came to the FOREGROUND)` → `onResume` → `ON_RESUME` → `onAttachedToWindow` →
`onWindowFocusChanged(true)`

*Finding:* the window is attached, and focus is gained, only **after** `onResume`. "Resumed"
does not yet mean "drawn and focused".

**Step 2: Background**

`onUserLeaveHint` → `onPause` → `onWindowFocusChanged(false)` → `onStop` → `onSaveInstanceState`,
plus `ProcessLifecycleOwner ON_PAUSE` → `ON_STOP (app went to the BACKGROUND)`

The process events are **posted about 700 ms after the Activity's `onPause`**, so where they
land relative to `onStop` is not fixed. In one recorded run they came after
`onSaveInstanceState`. In the next run `ON_PAUSE` came before `onStop`, and `ON_STOP` came between
`onStop` and `onSaveInstanceState`. App-wide foreground/background events are a separate,
debounced signal, not part of the Activity's call chain.

**Step 3: Foreground**

`onRestart` → `onStart` → `ON_START` → `onResume` → `ON_RESUME` → `onWindowFocusChanged(true)`

*Findings:* on API 28+ `onSaveInstanceState` runs **after** `onStop`. Returning goes through
`onRestart`, and **`onCreate` is not called again**. Coming back to the foreground, `ON_START` /
`ON_RESUME` follow the Activity's `onStart` / `onResume` immediately, with no debounce.

**Step 4: Rotation (configuration change)**

`onPause` → `onStop` → `onSaveInstanceState` → **`onDestroy (isFinishing = false,
isChangingConfigurations = true)`** → **`onCreate (savedInstanceState = present)`** → `onStart` →
**`onRestoreInstanceState`** → `onResume` → `onAttachedToWindow` → `onWindowFocusChanged(true)`

*Findings:* unlike iOS, rotation **destroys and re-creates** the Activity, a new instance with the
saved Bundle. `isChangingConfigurations = true` tells "temporary destroy" apart from "user
finished". **`ProcessLifecycleOwner` reports nothing**, because its ~700 ms delay exists exactly
so that a rotation does not look like the app going to the background.

**Step 5: Open ScreenB (Activity + Fragment + View)**

`MainActivity onUserLeaveHint` → `onPause` → `ScreenBActivity onCreate` → `onStart` →
`Fragment onAttach` → `onCreate` → `onCreateView` → `LifecycleView <init>` → `Fragment
onViewCreated` → `onViewStateRestored` → `onStart` → `ScreenBActivity onResume` → `Fragment
onResume` → `ScreenBActivity onAttachedToWindow` → `LifecycleView onAttachedToWindow` →
`onWindowVisibilityChanged(VISIBLE)` → `onMeasure` → `onSizeChanged(0×0 → 600×360)` → `onLayout` →
`onDraw` → `ScreenBActivity onWindowFocusChanged(true)` → **`MainActivity onStop`** →
`onSaveInstanceState`

*Findings:*
- The old Activity is **paused first**, and the new one fully starts and resumes.
  **Only then** is the old one stopped, about 0.5 s later, once B is drawn and covers it.
- The Fragment's whole creation runs **inside** `ScreenBActivity.onStart()`, and the Fragment
  resumes right after its Activity.
- The custom View is constructed in `onCreateView`, but is attached, measured, laid out and
  drawn only when the Activity's window is attached, after `onResume`.
- `onUserLeaveHint` also fires when the user starts another Activity, not only on Home.

**Step 6: Back to MainActivity**

`ScreenBActivity onPause` → `Fragment onPause` → `MainActivity onRestart` → `onStart` → `onResume`
→ focus moves → `LifecycleView onWindowVisibilityChanged(GONE)` → `ScreenBActivity onStop` →
`Fragment onStop` → **`ScreenBActivity onDestroy (isFinishing = true)`** → `LifecycleView
onDetachedFromWindow` → `Fragment onDestroyView` → `onDestroy` → `onDetach`

*Findings:* teardown is the mirror image: Activity first, Fragment inside it, the view is detached
before the Fragment's `onDestroyView`, and `onDetach` comes last. No `onSaveInstanceState` is
called for a finishing Activity, because there is nothing to restore.

**Steps 7–8: Dialog-themed Activity on top**

Open: `MainActivity onPause` → `DialogActivity onCreate → onStart → onResume` → focus moves.
**`MainActivity onStop` is never called.**
Close: `DialogActivity onPause` → **`MainActivity onResume`** (no `onRestart` / `onStart`) →
`DialogActivity onStop` → `onDestroy`.

*Finding:* **Paused ≠ Stopped.** An Activity that is still partly visible is only paused, and
resumes directly. This is the Android equivalent of the iOS page-sheet behaviour.

**Step 9: Finish**

`onPause` → `onStop` → `onDestroy (isFinishing = true)` → `ProcessLifecycleOwner ON_PAUSE` →
`ON_STOP` (no Activity left visible, so the app is in the background).

### 5.3 Automatic checks (all passed)

The Android scenario test asserts three ordering rules on the recorded trace:
1. Rotation calls `onDestroy` with `isChangingConfigurations=true`, then `onCreate` with saved state.
2. Opening ScreenB runs `Fragment.onCreateView` and `LifecycleView.onAttachedToWindow`.
3. Behind a dialog Activity, MainActivity gets `onPause` **but not** `onStop`.

## 6. iOS vs Android: side-by-side

| Situation | iOS (recorded) | Android (recorded) |
|---|---|---|
| Process start | `AppDelegate init` → will/didFinishLaunching | `Application <init>` → attachBaseContext → onCreate |
| UI becomes visible | `sceneWillEnterForeground` → VC appear callbacks | `onStart` (+ `ON_START`) |
| UI becomes interactive | `sceneDidBecomeActive` → `viewDidAppear` | `onResume` (+ `ON_RESUME`), then window focus |
| New screen on top | Old VC will/didDisappear; **old VC kept in memory** | Old Activity onPause → onStop (+ onSaveInstanceState); kept, can be killed |
| Back | Popped VC disappears and is **deallocated** (`deinit`) | Top Activity onPause → onStop → onDestroy(isFinishing=true) |
| Partial cover | Page sheet: **presenter gets no callbacks** | Dialog Activity: presenter **paused, not stopped** |
| Rotation | Same VC: `viewWillTransition` + new layout | Activity **destroyed and re-created** with a saved Bundle |
| Background | Scene resign/background; **no VC callbacks** | onPause → onStop → onSaveInstanceState; ON_STOP |
| Killed | **No callback** (willTerminate not called) | **No callback** (`onTerminate` never runs on devices) |
| One-time setup | `viewDidLoad` | `onCreate` (but runs again after rotation!) |
| View added to window | `willMove(toWindow:)` / `didMoveToWindow` | `onAttachedToWindow` |
| View layout and draw | `layoutSubviews` → `draw(_:)` | `onMeasure` → `onSizeChanged` → `onLayout` → `onDraw` |
| View removed | `willMove(toWindow: nil)` … `deinit` | `onDetachedFromWindow` |

## 7. Practical rules shown by the traces

1. **Save state when going to the background** (`sceneDidEnterBackground` / `onStop`), because no
   callback runs when the app is killed.
2. **Don't rely on "appear" callbacks for refreshes after a sheet or dialog closes.** The
   presenter may never disappear.
3. **On Android, survive re-creation**: keep state in `onSaveInstanceState` or a ViewModel. On
   iOS, handle size changes in `viewWillTransition` / layout callbacks.
4. **Do one-time view setup in `viewDidLoad` / `onCreateView`**, size-dependent work in
   `viewDidLayoutSubviews` / `onLayout` / `onSizeChanged`, and window-dependent work in
   `didMoveToWindow` / `onAttachedToWindow`.
5. **Use `isChangingConfigurations` / `isFinishing`** to tell a rotation from a real exit.
6. **For app-wide foreground/background**, use the scene delegate (iOS) or
   `ProcessLifecycleOwner` (Android), not individual screens.

## 8. Testing and results

| Platform | Environment | Test | Result |
|---|---|---|---|
| iOS | iPhone simulator, macOS runner (GitHub Actions) | XCUITest `testLifecycleScenarios`: 12 steps | ✅ Passed, 0 failures |
| Android | Android 10 emulator (Pixel 6 profile) | `LifecycleScenarioTest.runAllLifecycleScenarios`: 9 steps + 3 ordering assertions | ✅ Passed |

Recorded artefacts: `docs/ios-timeline.txt` (109 callbacks), `docs/android-timeline.txt`
(94 callbacks), raw traces and screenshots in `docs/`. Every push re-runs everything and refreshes
the [`results` branch](../../tree/results).

## 9. How to run

**Android:** open `android/` in Android Studio and run (watch the on-screen log), or run
`cd android && ./gradlew connectedDebugAndroidTest` with an emulator running.

**iOS:** on a Mac with Xcode 15+, run `brew install xcodegen && cd ios && xcodegen generate && open
LifecycleDemo.xcodeproj`, then run on a simulator, or press ⌘U for the scenario test.

## 10. Conclusion

Running the lifecycles produced precise, sometimes surprising evidence:
- iOS launch callbacks run in the *background* state.
- With scenes, the classic AppDelegate state methods are never called.
- A page sheet or a dialog Activity hides nothing from the screen behind it.
- Rotation is a layout change on iOS but a full re-creation on Android.
- Neither platform calls anything when the app is killed.

Seeing each state execute in order, on both platforms, turns the lifecycle diagrams into concrete
rules for writing correct apps.
