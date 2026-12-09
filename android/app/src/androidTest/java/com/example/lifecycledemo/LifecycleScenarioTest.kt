package com.example.lifecycledemo

import android.graphics.Bitmap
import android.util.Log
import androidx.lifecycle.Lifecycle
import androidx.test.core.app.ActivityScenario
import androidx.test.espresso.Espresso.onView
import androidx.test.espresso.Espresso.pressBack
import androidx.test.espresso.action.ViewActions.click
import androidx.test.espresso.matcher.ViewMatchers.withId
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
 * in the trace, checks key ordering rules, and saves the full trace + screenshots.
 * (Runs in the app's own process, so it can read LifecycleLog directly.)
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

    private fun List<LifecycleLog.Entry>.has(source: String, event: String, detail: String = "") =
        any { it.source == source && it.event == event && it.detail.contains(detail) }

    @Test fun runAllLifecycleScenarios() {
        // Application.<init>, attachBaseContext, onCreate were already logged at process start.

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

        LifecycleLog.mark("5. Navigate MainActivity → ScreenBActivity (Activity + Fragment + View)")
        onView(withId(R.id.btn_open_b)).perform(click())
        settle(2_500)
        screenshot("02_screen_b")

        LifecycleLog.mark("6. Back from ScreenB to MainActivity")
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

        // ---- Verify the key lifecycle rules actually happened ----
        val rotation = segment("4.")
        assertTrue("rotation destroys with isChangingConfigurations=true",
            rotation.has("MainActivity", "onDestroy", "isChangingConfigurations=true"))
        assertTrue("rotation re-creates with saved state",
            rotation.has("MainActivity", "onCreate", "present"))

        val toB = segment("5.")
        assertTrue(toB.has("LifecycleFragment", "onCreateView"))
        assertTrue(toB.has("LifecycleView", "onAttachedToWindow"))

        val dialog = segment("7.")
        assertTrue("MainActivity is paused behind a dialog", dialog.has("MainActivity", "onPause"))
        assertFalse("MainActivity is NOT stopped behind a dialog", dialog.has("MainActivity", "onStop"))
    }
}
