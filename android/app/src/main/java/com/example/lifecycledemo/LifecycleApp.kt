package com.example.lifecycledemo

import android.app.Application
import android.content.ComponentCallbacks2
import android.content.Context
import android.content.res.Configuration
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.ProcessLifecycleOwner
import com.example.lifecycledemo.LifecycleLog.Layer

/**
 * APP LIFECYCLE (process level), the Android counterpart of iOS's AppDelegate.
 *   constructor → attachBaseContext → onCreate → (Activities run)
 *   ProcessLifecycleOwner reports the whole app moving to the FOREGROUND (ON_START)
 *   or BACKGROUND (ON_STOP), like the iOS scene/app foreground and background callbacks.
 * Note: onTerminate() is never called on real devices; the process is just killed.
 */
class LifecycleApp : Application() {

    init { LifecycleLog.log(Layer.APP, "Application", "<init> (constructor)", "process started") }

    override fun attachBaseContext(base: Context) {
        LifecycleLog.log(Layer.APP, "Application", "attachBaseContext")
        super.attachBaseContext(base)
    }

    override fun onCreate() {
        LifecycleLog.log(Layer.APP, "Application", "onCreate", "before any Activity is created")
        super.onCreate()
        LifecycleLog.init(this)

        // JOB (Application.onCreate): one-time, app-wide setup before any screen exists.
        AppData.init(this)
        AppData.launchCount += 1
        LifecycleLog.job("Application", "One-time app setup",
            "init SharedPreferences + app-foreground observer, launch #${AppData.launchCount}")

        ProcessLifecycleOwner.get().lifecycle.addObserver(LifecycleEventObserver { _, event ->
            val meaning = when (event) {
                Lifecycle.Event.ON_START -> "app came to the FOREGROUND"
                Lifecycle.Event.ON_RESUME -> "app is interactive"
                Lifecycle.Event.ON_PAUSE -> "app lost focus"
                Lifecycle.Event.ON_STOP -> "app went to the BACKGROUND"
                else -> ""
            }
            LifecycleLog.log(Layer.APP, "ProcessLifecycleOwner", event.name, meaning)
            when (event) {
                Lifecycle.Event.ON_START ->
                    LifecycleLog.job("ProcessLifecycleOwner", "Refresh app-wide data", "e.g. re-check login, sync")
                Lifecycle.Event.ON_STOP -> {
                    AppData.flush()
                    LifecycleLog.job("ProcessLifecycleOwner", "Save app data to disk (app may be killed next)",
                        "draft=\"${AppData.draft}\", screenBVisits=${AppData.screenBVisits}")
                }
                else -> Unit
            }
        })
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        val o = if (newConfig.orientation == Configuration.ORIENTATION_LANDSCAPE) "landscape" else "portrait"
        LifecycleLog.log(Layer.APP, "Application", "onConfigurationChanged", "orientation=$o")
        super.onConfigurationChanged(newConfig)
    }

    @Suppress("DEPRECATION")
    override fun onTrimMemory(level: Int) {
        val name = when (level) {
            ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN -> "TRIM_MEMORY_UI_HIDDEN (all UI hidden)"
            ComponentCallbacks2.TRIM_MEMORY_BACKGROUND -> "TRIM_MEMORY_BACKGROUND"
            ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW -> "TRIM_MEMORY_RUNNING_LOW"
            else -> "level=$level"
        }
        LifecycleLog.log(Layer.APP, "Application", "onTrimMemory", name)
        LifecycleLog.job("Application", "Free memory", "drop in-memory caches (UI is hidden or memory is low)")
        super.onTrimMemory(level)
    }

    override fun onLowMemory() {
        LifecycleLog.log(Layer.APP, "Application", "onLowMemory")
        super.onLowMemory()
    }
}
