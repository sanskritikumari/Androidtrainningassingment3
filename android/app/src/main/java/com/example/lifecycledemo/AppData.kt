package com.example.lifecycledemo

import android.content.Context
import android.content.SharedPreferences
import androidx.core.content.edit

/** Small persistent store used to show WHICH lifecycle method saves and restores data. */
object AppData {
    private lateinit var prefs: SharedPreferences

    fun init(context: Context) {
        prefs = context.getSharedPreferences("lifecycle_demo", Context.MODE_PRIVATE)
    }

    fun reset() = prefs.edit(commit = true) { clear() }

    /** Synchronously write everything to disk: the "app is going to the background" job. */
    fun flush() = prefs.edit(commit = true) { }

    var draft: String
        get() = prefs.getString("draft", "") ?: ""
        set(value) = prefs.edit { putString("draft", value) }

    var screenBVisits: Int
        get() = prefs.getInt("screenBVisits", 0)
        set(value) = prefs.edit { putInt("screenBVisits", value) }

    var launchCount: Int
        get() = prefs.getInt("launchCount", 0)
        set(value) = prefs.edit { putInt("launchCount", value) }
}
