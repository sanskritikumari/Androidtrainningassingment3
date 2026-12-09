package com.example.lifecycledemo

import android.content.Context
import android.os.Bundle
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.TextView
import androidx.fragment.app.Fragment
import com.example.lifecycledemo.LifecycleLog.Layer

/**
 * FRAGMENT LIFECYCLE: a reusable UI piece with its own lifecycle AND a separate
 * view lifecycle (onCreateView … onDestroyView), nested inside its Activity's lifecycle.
 *
 *   onAttach → onCreate → onCreateView → onViewCreated → onViewStateRestored
 *   → onStart → onResume → onPause → onStop → onSaveInstanceState
 *   → onDestroyView → onDestroy → onDetach
 */
class LifecycleFragment : Fragment() {

    private fun log(event: String, detail: String = "") =
        LifecycleLog.log(Layer.FRAGMENT, "LifecycleFragment", event, detail)

    override fun onAttach(context: Context) { log("onAttach", "attached to ${context.javaClass.simpleName}"); super.onAttach(context) }

    override fun onCreate(savedInstanceState: Bundle?) {
        log("onCreate", "savedInstanceState=${if (savedInstanceState == null) "null" else "present"}")
        super.onCreate(savedInstanceState)
    }

    override fun onCreateView(inflater: LayoutInflater, container: ViewGroup?, savedInstanceState: Bundle?): View {
        log("onCreateView", "building the fragment's view")
        return LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(32, 48, 32, 32)
            addView(TextView(context).apply {
                text = "Screen B: Activity → Fragment → custom View.\nPress Back and watch the teardown order."
                textSize = 16f
                gravity = Gravity.CENTER
            })
            addView(LifecycleView(context), LinearLayout.LayoutParams(600, 360).apply { topMargin = 48 })
        }
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) { log("onViewCreated"); super.onViewCreated(view, savedInstanceState) }
    override fun onViewStateRestored(savedInstanceState: Bundle?) { log("onViewStateRestored"); super.onViewStateRestored(savedInstanceState) }
    override fun onStart() { log("onStart"); super.onStart() }
    override fun onResume() { log("onResume"); super.onResume() }
    override fun onPause() { log("onPause"); super.onPause() }
    override fun onStop() { log("onStop"); super.onStop() }
    override fun onSaveInstanceState(outState: Bundle) { log("onSaveInstanceState"); super.onSaveInstanceState(outState) }
    override fun onDestroyView() { log("onDestroyView", "view is torn down, Fragment object may live on"); super.onDestroyView() }
    override fun onDestroy() { log("onDestroy"); super.onDestroy() }
    override fun onDetach() { log("onDetach"); super.onDetach() }
}
