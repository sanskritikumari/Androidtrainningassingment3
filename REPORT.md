# Project Report: App and View Lifecycles on iOS and Android

**Assignment:** Part 1: understand the App and View life cycle by executing each state of the app and view delegates.
Part 2: order of execution, and which method/state performs a specific job (section 8).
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

**Part 2** goes further: every lifecycle method now **performs the real job it is meant for**
(build the UI once, restore a draft, refresh data, size-based layout, start and stop a timer,
save data before the app can be killed, clean up). Each job is logged as a `↳ JOB` line directly
under the callback that ran it. The tests check that each job happens in the correct callback,
and that the saved data survives a real process kill.

## 2. Objectives

1. Implement **every** callback of the app delegate, scene delegate, view controller and view
   on iOS, and of the Application, Activity, Fragment and View on Android.
2. Trigger each lifecycle state deliberately and record the exact execution order.
3. Explain each transition and the rules it shows (what is called once, what repeats, what is
   *not* called).
4. Compare the iOS and Android models side by side.
5. **(Part 2)** Show the order of execution and which method or state performs each specific job,
   proven by real jobs running inside those methods.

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

*(Part 1 view: lifecycle callbacks only. The `↳ JOB` lines that the current traces also contain
are explained in section 8.)*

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

*(Part 1 view: lifecycle callbacks only. `↳ JOB` lines are explained in section 8.)*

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

## 8. Part 2: Order of execution and which method does which job

### 8.1 How it is demonstrated

Each lifecycle method now does real work, not just logging, and records that work as a
`↳ JOB` line right after its callback. A few small features make the jobs visible:
a **draft text field** (saved and restored), a **visit counter** (refreshed every time), a
**stopwatch** (runs only while on screen), a **pulsing custom view** (animation tied to the
window), a **landscape layout switch**, and **persistent app data** (saved on backgrounding,
checked after a real kill).

### 8.2 iOS: one visit to Screen B, recorded (`docs/ios-timeline.txt`, step 2)

| # | Method that runs | Job it performs | Why this method |
|---|---|---|---|
| 1 | `init` (property initialisers) | `LifecycleView init(frame:)` | Objects can be created before the view exists |
| 2 | `loadView` | creates the root view | Only builds `view`, no content yet |
| 3 | `viewDidLoad` | **Build UI once + restore draft** | Runs exactly once per controller, and the view now exists |
| 4 | `viewWillAppear` | **Refresh data on every appearance** (visit #1, #2, #3…) | Runs every time the screen is about to show |
| 5 | `didMoveToWindow` (view) | **Start pulse animation** | Only now is the view really on screen |
| 6 | `viewDidLayoutSubviews` | **Size-based layout** (pill-shaped stopwatch, radius = height/2) | Final sizes are known only after layout |
| 7 | `layoutSubviews` (view) | **Size-based geometry** (corner radius 20% of height) | The view's own size is final here |
| 8 | `draw(_:)` (view) | **Custom drawing** | Called when the content must be (re)drawn |
| 9 | `viewDidAppear` | **Start stopwatch timer** | The screen is fully visible and the transition has finished |
| 10 | `viewWillDisappear` | **Stop timer + save draft** | Last moment while the screen and its data are still on screen |
| 11 | `didMoveToWindow` (window = nil) | **Stop pulse animation** | The view left the screen |
| 12 | `viewDidDisappear` | **Release resources** (keyboard, camera/location) | The screen is gone |
| 13 | `deinit` | **Final cleanup** (invalidate timer) | The controller is being freed |

Recorded evidence from the run:
- **Restore and save:** the first visit logged `draft restored = ""`. On leaving, it logged
  `draft saved = "Hello lifecycle"`, and the second visit logged
  `draft restored = "Hello lifecycle"` in `viewDidLoad`.
- **Refresh:** the visit counter went from #1 to #2, because `viewWillAppear` runs on every
  visit.
- **Stopwatch:** it started only in `viewDidAppear`, roughly 0.5 s after `viewWillAppear`, once
  the push animation had finished. It stopped in `viewWillDisappear`, at "stopped at 7s".

**App-level jobs (iOS), recorded:**

| Method / state | Job it performs (recorded) |
|---|---|
| `application(_:didFinishLaunchingWithOptions:)` | **One-time app setup**: observers, launch counter (`launch #1`) |
| `scene(_:willConnectTo:options:)` | **Create the window and root screen** |
| `sceneWillEnterForeground` | **Refresh data that may be stale** (login, feed) |
| `sceneDidBecomeActive` | **Resume app-wide work** (session clock started) |
| `sceneWillResignActive` | **Pause app-wide work** (`session clock stopped after 48s`) |
| `sceneDidEnterBackground` | **Save user data** (`draft="Hello lifecycle", screenBVisits=2`) |
| `viewWillTransition(to:with:)` (ScreenA) | **Adapt layout to new size**: buttons become horizontal in landscape |

**Proof that saving in `sceneDidEnterBackground` is right (step 13):** after the app was
**killed** (no callback ran, step 12), it was launched again. The trace shows
`One-time app setup … launch #2`, then ScreenB logged
`draft restored = "Hello lifecycle"` and `visit #3`. The data saved before the kill survived,
and the UI test asserts this.

### 8.3 Android: one visit to Screen B, recorded (`docs/android-timeline.txt`, step 5)

| # | Method that runs | Job it performs | Why this method |
|---|---|---|---|
| 1 | `MainActivity.onPause` | (stop interactive work) | The old screen leaves the foreground first |
| 2 | `ScreenBActivity.onCreate` / `onStart` | creates the Activity; the Fragment is added | — |
| 3 | `LifecycleView` constructor | **Create paint objects once** | Never allocate inside `onDraw` |
| 4 | `Fragment.onCreateView` | **Build the view hierarchy** | Its only job is to return the view |
| 5 | `Fragment.onViewCreated` | **Bind views + restore saved data** (`draft restored = ""`) | The view now exists, so it is safe to fill |
| 6 | `Fragment.onStart` | **Refresh data on every start** (`visit #1`) | Runs each time it becomes visible |
| 7 | `Fragment.onResume` | **Start stopwatch** | Interactive from now on |
| 8 | `View.onAttachedToWindow` | **Start pulse animation** | The view is in a window |
| 9 | `View.onSizeChanged` | **Size-based geometry** (radius 64 px) | First moment the real size is known |
| 10 | `View.onDraw` | **Custom drawing** (prepared objects) | Drawing only |
| 11 | `MainActivity.onStop` | **Unregister log listener** | The old screen is no longer visible |

Going back (step 6), recorded in this order: `Fragment.onPause` → **Stop stopwatch + save draft**
(`draft saved = "Hello lifecycle"`); `MainActivity.onStart` → **Register log listener**;
`Fragment.onStop` → **Release heavy resources**; `View.onDetachedFromWindow` → **Cancel pulse
animation**; `Fragment.onDestroyView` → **Clear view references**. On the second visit (step 6b),
`onViewCreated` logged `draft restored = "Hello lifecycle"` and `onStart` logged `visit #2`.

**App-level jobs (Android), recorded:**

| Method / state | Job it performs (recorded) |
|---|---|
| `Application.onCreate` | **One-time app setup**: SharedPreferences, foreground observer (`launch #1`) |
| `MainActivity.onCreate` (first time) | **Build UI + one-time screen setup** (`savedInstanceState == null`) |
| `MainActivity.onCreate` (after rotation) | **Build UI again, skip one-time work**: state comes from the Bundle |
| `MainActivity.onStart` / `onStop` | **Register / unregister the log listener**, only while visible |
| `MainActivity.onDestroy` | **Final cleanup**: "temporary destroy (rotation)" vs "real exit" via `isChangingConfigurations` |
| `ProcessLifecycleOwner ON_START` | **Refresh app-wide data** |
| `ProcessLifecycleOwner ON_STOP` | **Save app data to disk** (`draft="Hello lifecycle", screenBVisits=2`) |
| `Application.onTrimMemory` | **Free memory**: drop caches |

### 8.4 Quick reference: job → method

| Job | iOS | Android |
|---|---|---|
| One-time app setup | `didFinishLaunchingWithOptions` | `Application.onCreate` |
| Create window / first screen | `scene(_:willConnectTo:)` | `Activity.onCreate` |
| Build a screen's UI once | `viewDidLoad` | `onCreate` (Activity), `onCreateView` (Fragment) |
| Restore saved data / UI state | `viewDidLoad` (+ state restoration) | `onViewCreated`, `onCreate(savedInstanceState)`, `onRestoreInstanceState` |
| Refresh data every time it shows | `viewWillAppear` | `onStart` |
| Size-based layout | `viewDidLayoutSubviews`, `layoutSubviews` | `onSizeChanged`, `onLayout` |
| Custom drawing | `draw(_:)` | `onDraw` |
| Start timers, animation, camera, sensors | `viewDidAppear`, view `didMoveToWindow` | `onResume`, view `onAttachedToWindow` |
| Stop them + save a draft | `viewWillDisappear`, `didMoveToWindow(nil)` | `onPause`, view `onDetachedFromWindow` |
| Release heavy resources | `viewDidDisappear` | `onStop` |
| Pause / resume app-wide work | `sceneWillResignActive` / `sceneDidBecomeActive` | `onPause` / `onResume`, `ON_PAUSE` / `ON_RESUME` |
| **Save data before a possible kill** | **`sceneDidEnterBackground`** | **`onStop`**, `ON_STOP`, `onSaveInstanceState` |
| Adapt to rotation | `viewWillTransition(to:with:)` | Re-creation: guard with `savedInstanceState`, keep state in Bundle/ViewModel |
| Free memory | `didReceiveMemoryWarning` | `onTrimMemory` |
| Final cleanup | `deinit` | `onDestroy` (check `isFinishing`), `onDestroyView` |

### 8.5 Pitfalls found by actually running it

1. **`viewDidLayoutSubviews` is not "everything is laid out".** The first recorded run logged
   `stopwatch corner radius = height/2 = 0`. The label sits inside a `UIStackView`, which lays out
   its own children in *its* `layoutSubviews`, after the controller's `viewDidLayoutSubviews`.
   The fix is to call `content.layoutIfNeeded()` before reading nested sizes (or do the work in
   that view's own `layoutSubviews`). After the fix the recorded value is
   `height/2 = 22` (the label is 44 pt tall).
2. **`onCreate` runs again after rotation.** One-time work must be guarded
   (`savedInstanceState == null`), as the two different `MainActivity` onCreate jobs show.
3. **Starting work in `viewWillAppear` / `onStart` is too early for "fully visible" work.** The
   stopwatch is started in `viewDidAppear` / `onResume` and stopped in their mirror methods, so
   it never runs off screen.
4. **A corner radius doesn't clip custom drawing.** The `layoutSubviews` job set
   `cornerRadius = 24`, but the screenshot showed square corners, because the content painted
   in `draw(_:)` isn't clipped by default. Setting `clipsToBounds = true` fixed it. The job ran
   in the right place, but the screenshot exposed a missing property.
5. **Saving in `viewWillDisappear` / `onPause` covers navigation, but only
   `sceneDidEnterBackground` / `onStop` covers backgrounding and kills.** Step 13 proves the
   iOS data survived a kill.

## 9. Testing and results

| Platform | Environment | Test | Result |
|---|---|---|---|
| iOS | iPhone simulator, macOS runner (GitHub Actions) | XCUITest `testLifecycleScenarios`: 15 steps, incl. draft restore, visit counter and **relaunch after kill** | ✅ Passed, 0 failures |
| Android | Android 10 emulator (Pixel 6 profile) | `LifecycleScenarioTest`: 11 steps, 4 ordering assertions + 11 **job-in-the-right-callback** assertions | ✅ Passed |

**Android job assertions** (`assertJobIn`) check that each job is logged inside its callback,
with no other callback of the same component in between:
- `onCreate` → "Build UI again, skip one-time work" (after rotation)
- `onStart` → "Register log listener"
- Fragment `onCreateView` / `onViewCreated` / `onStart` / `onResume` / `onPause` / `onDestroyView`
- View `onAttachedToWindow` / `onSizeChanged` / `onDetachedFromWindow`

The draft must also be saved in `onPause` and restored on the second visit.

**iOS assertions:** the visit label reads #1, #2 and then #3 after the relaunch, and the draft field
holds "Hello lifecycle" on the second visit **and after the app was killed and relaunched**.

Recorded artefacts: `docs/ios-timeline.txt`, `docs/android-timeline.txt`, the raw traces and
screenshots in `docs/`. Every push re-runs everything and refreshes the
[`results` branch](../../tree/results).

## 10. How to run

**Android:** open `android/` in Android Studio and run (watch the on-screen log: purple
`↳ JOB` lines show the work each method does), or run
`cd android && ./gradlew connectedDebugAndroidTest` with an emulator running.

**iOS:** on a Mac with Xcode 15+, run `brew install xcodegen && cd ios && xcodegen generate && open
LifecycleDemo.xcodeproj`, then run on a simulator, or press ⌘U for the scenario test.

## 11. Conclusion

Running the lifecycles produced precise, sometimes surprising evidence:
- iOS launch callbacks run in the *background* state.
- With scenes, the classic AppDelegate state methods are never called.
- A page sheet or a dialog Activity hides nothing from the screen behind it.
- Rotation is a layout change on iOS but a full re-creation on Android.
- Neither platform calls anything when the app is killed.

Part 2 turned those rules into working code. Each job sits in the method whose timing fits it:
build once, refresh on appear, lay out when sizes are final, run only while visible, save before
the app can be killed, clean up at the end. The automated checks, including a real kill and
relaunch, show that the placement is correct on both platforms.
