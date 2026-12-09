package com.example.lifecycledemo

import android.content.res.Configuration
import android.os.Bundle
import androidx.appcompat.app.AppCompatActivity
import com.example.lifecycledemo.LifecycleLog.Layer

/**
 * ACTIVITY LIFECYCLE, the Android counterpart of iOS's UIViewController lifecycle.
 * Logs every callback on ENTRY (before super), so the trace shows the true call order
 * and that Fragment callbacks run INSIDE the Activity's super.onStart() / onResume() etc.
 *
 *   onCreate → onStart → (onRestoreInstanceState) → onResume → [running]
 *   → onPause → onStop → (onSaveInstanceState) → onDestroy
 *   onStop → onRestart → onStart → onResume   (coming back)
 */
abstract class LoggingActivity : AppCompatActivity() {

    private val name: String get() = javaClass.simpleName
    private fun log(event: String, detail: String = "") = LifecycleLog.log(Layer.ACTIVITY, name, event, detail)

    override fun onCreate(savedInstanceState: Bundle?) {
        log("onCreate", "savedInstanceState=${if (savedInstanceState == null) "null (fresh start)" else "present (re-created)"}")
        super.onCreate(savedInstanceState)
    }

    override fun onStart() { log("onStart", "visible"); super.onStart() }

    override fun onRestoreInstanceState(savedInstanceState: Bundle) {
        log("onRestoreInstanceState"); super.onRestoreInstanceState(savedInstanceState)
    }

    override fun onResume() { log("onResume", "in the foreground, interactive"); super.onResume() }

    override fun onAttachedToWindow() { log("onAttachedToWindow"); super.onAttachedToWindow() }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        log("onWindowFocusChanged", "hasFocus=$hasFocus"); super.onWindowFocusChanged(hasFocus)
    }

    override fun onUserLeaveHint() {
        log("onUserLeaveHint", "user-initiated leave: Home, or starting another Activity")
        super.onUserLeaveHint()
    }

    override fun onPause() { log("onPause", "losing the foreground"); super.onPause() }

    override fun onSaveInstanceState(outState: Bundle) {
        log("onSaveInstanceState", "saving UI state"); super.onSaveInstanceState(outState)
    }

    override fun onStop() { log("onStop", "no longer visible"); super.onStop() }

    override fun onRestart() { log("onRestart", "coming back from stopped"); super.onRestart() }

    override fun onDestroy() {
        log("onDestroy", "isFinishing=$isFinishing, isChangingConfigurations=$isChangingConfigurations")
        super.onDestroy()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        log("onConfigurationChanged"); super.onConfigurationChanged(newConfig)
    }
}
