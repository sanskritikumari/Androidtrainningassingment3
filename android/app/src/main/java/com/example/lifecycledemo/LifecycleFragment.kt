package com.example.lifecycledemo

import android.content.Context
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import androidx.fragment.app.Fragment
import com.example.lifecycledemo.LifecycleLog.Layer

/**
 * FRAGMENT LIFECYCLE: a reusable UI piece with its own lifecycle AND a separate
 * view lifecycle (onCreateView … onDestroyView), nested inside its Activity's lifecycle.
 *
 * Each callback also does the JOB it is meant for:
 *   onCreateView        → build the view hierarchy
 *   onViewCreated       → bind views + restore the saved draft / stopwatch value
 *   onStart             → refresh data every time it becomes visible (visit counter)
 *   onResume            → start the stopwatch (only while interactive)
 *   onPause             → stop the stopwatch + save the draft
 *   onStop              → release heavy resources
 *   onSaveInstanceState → save transient UI state for re-creation
 *   onDestroyView       → clear view references (avoid leaking the old view)
 */
class LifecycleFragment : Fragment() {

    private fun log(event: String, detail: String = "") =
        LifecycleLog.log(Layer.FRAGMENT, "LifecycleFragment", event, detail)
    private fun job(job: String, detail: String = "") = LifecycleLog.job("LifecycleFragment", job, detail)

    private var visitLabel: TextView? = null
    private var stopwatchLabel: TextView? = null
    private var draftInput: EditText? = null
    private var seconds = 0
    private val handler = Handler(Looper.getMainLooper())
    private val tick = object : Runnable {
        override fun run() {
            seconds++
            stopwatchLabel?.text = "%02d:%02d".format(seconds / 60, seconds % 60)
            handler.postDelayed(this, 1_000)
        }
    }

    override fun onAttach(context: Context) { log("onAttach", "attached to ${context.javaClass.simpleName}"); super.onAttach(context) }

    override fun onCreate(savedInstanceState: Bundle?) {
        log("onCreate", "savedInstanceState=${if (savedInstanceState == null) "null" else "present"}")
        super.onCreate(savedInstanceState)
    }

    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        log("onCreateView", "building the fragment's view")
        val root = LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(32, 32, 32, 32)
        }
        visitLabel = TextView(root.context).apply { id = R.id.visit_label; textSize = 16f; gravity = Gravity.CENTER }
        stopwatchLabel = TextView(root.context).apply {
            id = R.id.stopwatch_label; textSize = 28f; gravity = Gravity.CENTER; text = "00:00"
        }
        draftInput = EditText(root.context).apply {
            id = R.id.draft_input
            hint = "Type a draft: saved in onPause"
            isSingleLine = true
        }
        root.addView(visitLabel)
        root.addView(stopwatchLabel)
        root.addView(draftInput, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        root.addView(LifecycleView(root.context), LinearLayout.LayoutParams(600, 320).apply { topMargin = 32 })
        job("Build the view hierarchy", "labels, draft field, custom LifecycleView")
        return root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        log("onViewCreated")
        super.onViewCreated(view, savedInstanceState)
        seconds = savedInstanceState?.getInt(KEY_SECONDS) ?: 0
        draftInput?.setText(AppData.draft)
        job("Bind views + restore saved data", "draft restored = \"${AppData.draft}\", stopwatch = ${seconds}s")
    }

    override fun onViewStateRestored(savedInstanceState: Bundle?) { log("onViewStateRestored"); super.onViewStateRestored(savedInstanceState) }

    override fun onStart() {
        log("onStart")
        super.onStart()
        AppData.screenBVisits += 1
        visitLabel?.text = "Visit #${AppData.screenBVisits} (refreshed in onStart)"
        job("Refresh data on every start", "visit #${AppData.screenBVisits}")
    }

    override fun onResume() {
        log("onResume")
        super.onResume()
        handler.postDelayed(tick, 1_000)
        job("Start stopwatch", "only while the screen is interactive")
    }

    override fun onPause() {
        log("onPause")
        super.onPause()
        handler.removeCallbacks(tick)
        AppData.draft = draftInput?.text?.toString().orEmpty()
        job("Stop stopwatch + save draft", "stopped at ${seconds}s, draft saved = \"${AppData.draft}\"")
    }

    override fun onStop() {
        log("onStop")
        super.onStop()
        job("Release heavy resources", "would stop camera, sensors or location updates here")
    }

    override fun onSaveInstanceState(outState: Bundle) {
        log("onSaveInstanceState")
        super.onSaveInstanceState(outState)
        outState.putInt(KEY_SECONDS, seconds)
        job("Save transient UI state", "stopwatch=${seconds}s into the Bundle (for re-creation)")
    }

    override fun onDestroyView() {
        log("onDestroyView", "view is torn down, Fragment object may live on")
        super.onDestroyView()
        visitLabel = null; stopwatchLabel = null; draftInput = null
        job("Clear view references", "avoid leaking the destroyed view")
    }

    override fun onDestroy() { log("onDestroy"); super.onDestroy() }
    override fun onDetach() { log("onDetach"); super.onDetach() }

    private companion object { const val KEY_SECONDS = "seconds" }
}
