package com.example.lifecycledemo

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.CopyOnWriteArrayList

/**
 * Records every lifecycle callback in the exact order it executes.
 * Each entry goes to: the on-screen log (MainActivity), Logcat (tag "LIFECYCLE")
 * and files/lifecycle_trace.txt. Same line format as the iOS app:
 *   timestamp|LAYER|source|event|detail
 */
object LifecycleLog {

    /** JOB = the real work a lifecycle method performs (logged right after its callback). */
    enum class Layer { APP, ACTIVITY, FRAGMENT, VIEW, JOB, STEP }

    fun job(source: String, job: String, detail: String = "") = log(Layer.JOB, source, job, detail)

    data class Entry(
        val seq: Int, val time: Long, val layer: Layer,
        val source: String, val event: String, val detail: String
    ) {
        fun line() = "${iso.format(Date(time))}|$layer|$source|$event|$detail"
    }

    private val iso = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
        .apply { timeZone = TimeZone.getTimeZone("UTC") }

    private val _entries = mutableListOf<Entry>()
    val entries: List<Entry> get() = synchronized(this) { _entries.toList() }

    private val listeners = CopyOnWriteArrayList<() -> Unit>()
    private val onceKeys = mutableSetOf<String>()
    private var file: File? = null
    private val main = Handler(Looper.getMainLooper())
    @Volatile private var refreshPosted = false

    /** Called from Application.onCreate; earlier entries (constructor, attachBaseContext) are kept. */
    @Synchronized fun init(context: Context) {
        file = File(context.filesDir, "lifecycle_trace.txt").apply {
            writeText(_entries.joinToString("") { it.line() + "\n" })
        }
    }

    @Synchronized fun log(layer: Layer, source: String, event: String, detail: String = "") {
        val entry = Entry(_entries.size + 1, System.currentTimeMillis(), layer, source, event, detail)
        _entries += entry
        val line = entry.line()
        Log.d("LIFECYCLE", line)
        file?.appendText(line + "\n")
        postRefresh()
    }

    /** onMeasure / onLayout / onDraw run many times: log only the first per attach cycle. */
    @Synchronized fun logOnce(layer: Layer, source: String, event: String, detail: String = "") {
        if (onceKeys.add("$source.$event")) log(layer, source, event, detail)
    }

    @Synchronized fun resetCycle(source: String) {
        onceKeys.removeAll { it.startsWith("$source.") }
    }

    /** Used by the instrumented test to label each scenario in the trace. */
    fun mark(step: String) = log(Layer.STEP, "Test", step)

    @Synchronized fun clearScreen() { _entries.clear(); postRefresh() }

    fun dump(): String = entries.joinToString("\n") { it.line() }

    fun addListener(l: () -> Unit) = listeners.add(l)
    fun removeListener(l: () -> Unit) = listeners.remove(l)

    private fun postRefresh() {
        if (refreshPosted) return
        refreshPosted = true
        main.postDelayed({
            refreshPosted = false
            listeners.forEach { it() }
        }, 250)
    }
}
