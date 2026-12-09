package com.example.lifecycledemo

import android.graphics.Bitmap
import android.util.Log
import androidx.lifecycle.Lifecycle
import androidx.test.core.app.ActivityScenario
import androidx.test.espresso.Espresso.onView
import androidx.test.espresso.Espresso.pressBack
import androidx.test.espresso.action.ViewActions.click
import androidx.test.espresso.action.ViewActions.closeSoftKeyboard
import androidx.test.espresso.action.ViewActions.replaceText
import androidx.test.espresso.assertion.ViewAssertions.matches
import androidx.test.espresso.matcher.ViewMatchers.withId
import androidx.test.espresso.matcher.ViewMatchers.withSubstring
import androidx.test.espresso.matcher.ViewMatchers.withText
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.services.storage.TestStorage
import com.example.lifecycledemo.LifecycleLog.Layer
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Drives the app through every lifecycle scenario on an emulator, labels each step
 * in the trace, checks ordering rules AND that each job runs in the right callback,
 * then saves the full trace + screenshots. Runs in the app's process, so it can read
 * LifecycleLog directly.
 */
@RunWith(AndroidJUnit4::class)
class LifecycleScenarioTest {

    private fun settle(ms: Long = 1_500) {
        InstrumentationRegistry.getInstrumentation().waitForIdleSync()
        Thread.sleep(ms)
    }

    private fun screenshot(name: String) {
        runCatching {
            val bmp = InstrumentationRegistry.getInstrumentation().uiAutomation.takeScreenshot()
            TestStorage().openOutputFile("screenshots/$name.png").use {
                bmp.compress(Bitmap.CompressFormat.PNG, 100, it)
            }
        }.onFailure { Log.w("LifecycleTest", "screenshot $name failed", it) }
    }

    /** Entries logged between the STEP marker starting with [prefix] and the next marker. */
    private fun segment(prefix: String): List<LifecycleLog.Entry> {
        val all = LifecycleLog.entries
        val start = all.indexOfFirst { it.layer == Layer.STEP && it.event.startsWith(prefix) }
        if (start < 0) return emptyList()
        val rest = all.drop(start + 1)
        val end = rest.indexOfFirst { it.layer == Layer.STEP }
        return if (end < 0) rest else rest.take(end)
    }

    private fun List<LifecycleLog.Entry>.indexOf(source: String, event: String) =
        indexOfFirst { it.source == source && it.event.startsWith(event) }

    private fun List<LifecycleLog.Entry>.has(source: String, event: String, detail: String = "") =
        any { it.source == source && it.event.startsWith(event) && it.detail.contains(detail) }

    /** Asserts that [job] is logged right after the callback [callback] of [source] (same callback). */
    private fun List<LifecycleLog.Entry>.assertJobIn(source: String, callback: String, job: String) {
        val c = indexOf(source, callback)
        val j = indexOf(source, job)
        assertTrue("$callback logged for $source", c >= 0)
        assertTrue("job '$job' logged for $source", j >= 0)
        assertTrue("job '$job' comes after $callback", j > c)
        val between = subList(c + 1, j)
        assertTrue("job '$job' runs inside $callback (no other $source callback in between)",
            between.none { it.source == source && it.layer != Layer.JOB })
    }

    @Test fun runAllLifecycleScenarios() {
        // Application.<init>, attachBaseContext, onCreate (+ one-time setup job) were logged at process start.
        AppData.reset()   // repeatable visit counter and draft

        LifecycleLog.mark("1. Cold launch of MainActivity")
        val scenario = ActivityScenario.launch(MainActivity::class.java)
        settle(2_000)
        screenshot("01_launch")

        LifecycleLog.mark("2. App goes to the background (like pressing Home)")
        scenario.moveToState(Lifecycle.State.CREATED)
        settle(2_000)   // ProcessLifecycleOwner waits ~700 ms before reporting ON_STOP

        LifecycleLog.mark("3. App returns to the foreground")
        scenario.moveToState(Lifecycle.State.RESUMED)
        settle()

        LifecycleLog.mark("4. Configuration change (rotation): Activity destroyed and re-created")
        scenario.recreate()
        settle()

        LifecycleLog.mark("5. Navigate MainActivity → ScreenBActivity (visit 1), type a draft")
        onView(withId(R.id.btn_open_b)).perform(click())
        settle(2_000)
        onView(withId(R.id.draft_input)).perform(replaceText("Hello lifecycle"), closeSoftKeyboard())
        onView(withId(R.id.visit_label)).check(matches(withSubstring("Visit #1")))
        settle(1_500)
        screenshot("02_screen_b")

        LifecycleLog.mark("6. Back from ScreenB to MainActivity (draft saved in onPause)")
        pressBack()
        settle(2_500)

        LifecycleLog.mark("6b. Open ScreenB again (draft restored in onViewCreated, visit 2)")
        onView(withId(R.id.btn_open_b)).perform(click())
        settle(2_000)
        onView(withId(R.id.draft_input)).check(matches(withText("Hello lifecycle")))
        onView(withId(R.id.visit_label)).check(matches(withSubstring("Visit #2")))
        screenshot("02b_screen_b_restored")

        LifecycleLog.mark("6c. Back to MainActivity")
        pressBack()
        settle(2_500)

        LifecycleLog.mark("7. Open dialog-themed Activity (MainActivity stays partly visible)")
        onView(withId(R.id.btn_open_dialog)).perform(click())
        settle(2_000)
        screenshot("03_dialog")

        LifecycleLog.mark("8. Close the dialog Activity")
        pressBack()
        settle(2_000)
        screenshot("04_log_screen")

        LifecycleLog.mark("9. Finish: MainActivity is closed and destroyed")
        scenario.close()
        settle(2_000)

        LifecycleLog.mark("END of scenarios")
        TestStorage().openOutputFile("lifecycle-trace-android.txt").use {
            it.write((LifecycleLog.dump() + "\n").toByteArray())
        }

        // ---- 1. Ordering rules ----
        val rotation = segment("4.")
        assertTrue("rotation destroys with isChangingConfigurations=true",
            rotation.has("MainActivity", "onDestroy", "isChangingConfigurations=true"))
        assertTrue("rotation re-creates with saved state", rotation.has("MainActivity", "onCreate", "present"))

        val dialog = segment("7.")
        assertTrue("MainActivity is paused behind a dialog", dialog.has("MainActivity", "onPause"))
        assertFalse("MainActivity is NOT stopped behind a dialog", dialog.has("MainActivity", "onStop"))

        // ---- 2. Each job runs inside the callback meant for it ----
        rotation.assertJobIn("MainActivity", "onCreate", "Build UI again, skip one-time work")
        rotation.assertJobIn("MainActivity", "onStart", "Register log listener")

        val toB = segment("5.")
        toB.assertJobIn("LifecycleFragment", "onCreateView", "Build the view hierarchy")
        toB.assertJobIn("LifecycleFragment", "onViewCreated", "Bind views + restore saved data")
        toB.assertJobIn("LifecycleFragment", "onStart", "Refresh data on every start")
        toB.assertJobIn("LifecycleFragment", "onResume", "Start stopwatch")
        toB.assertJobIn("LifecycleView", "onAttachedToWindow", "Start pulse animation")
        toB.assertJobIn("LifecycleView", "onSizeChanged", "Size-based geometry")

        val back = segment("6.")
        back.assertJobIn("LifecycleFragment", "onPause", "Stop stopwatch + save draft")
        back.assertJobIn("LifecycleFragment", "onDestroyView", "Clear view references")
        back.assertJobIn("LifecycleView", "onDetachedFromWindow", "Cancel pulse animation")
        assertTrue("draft saved in onPause", back.has("LifecycleFragment", "Stop stopwatch + save draft", "Hello lifecycle"))

        assertTrue("draft restored on the second visit",
            segment("6b.").has("LifecycleFragment", "Bind views + restore saved data", "Hello lifecycle"))
    }
}
