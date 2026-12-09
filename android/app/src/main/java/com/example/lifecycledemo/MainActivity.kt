package com.example.lifecycledemo

import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.os.Bundle
import android.view.ViewGroup
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.example.lifecycledemo.LifecycleLog.Layer

/** Screen A: shows the live lifecycle log and buttons that trigger each scenario. */
class MainActivity : LoggingActivity() {

    private lateinit var list: RecyclerView
    private val adapter = LogAdapter()
    private val refresh: () -> Unit = {
        adapter.submit(LifecycleLog.entries)
        if (adapter.itemCount > 0) list.scrollToPosition(adapter.itemCount - 1)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        title = "Lifecycle Log"

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 16, 24, 0)
        }
        root.addView(button(R.id.btn_open_b, "Open Screen B (Activity + Fragment + View)") {
            startActivity(Intent(this, ScreenBActivity::class.java))
        })
        root.addView(button(R.id.btn_open_dialog, "Open Dialog Activity (partly covers this)") {
            startActivity(Intent(this, DialogActivity::class.java))
        })
        root.addView(button(R.id.btn_clear, "Clear screen log") { LifecycleLog.clearScreen() })

        list = RecyclerView(this).apply {
            id = R.id.log_list
            layoutManager = LinearLayoutManager(this@MainActivity)
            adapter = this@MainActivity.adapter
        }
        root.addView(list, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        setContentView(root)

        // JOB (onCreate): build the UI. NOTE: onCreate runs AGAIN after rotation, so
        // truly one-time work is guarded with savedInstanceState == null.
        if (savedInstanceState == null) {
            LifecycleLog.job("MainActivity", "Build UI + one-time screen setup", "first creation (savedInstanceState == null)")
        } else {
            LifecycleLog.job("MainActivity", "Build UI again, skip one-time work",
                "re-created after a configuration change; state comes from the Bundle")
        }
    }

    override fun onStart() {
        super.onStart()
        // JOB (onStart): start observing data only while the screen is visible.
        LifecycleLog.addListener(refresh)
        refresh()
        LifecycleLog.job("MainActivity", "Register log listener + refresh list", "visible from now on")
    }

    override fun onStop() {
        super.onStop()
        // JOB (onStop): stop observing; the screen is no longer visible.
        LifecycleLog.removeListener(refresh)
        LifecycleLog.job("MainActivity", "Unregister log listener", "no UI updates while hidden")
    }

    override fun onDestroy() {
        super.onDestroy()
        LifecycleLog.job("MainActivity", "Final cleanup",
            if (isChangingConfigurations) "temporary destroy (rotation): keep shared state"
            else "real exit (isFinishing=$isFinishing): release everything")
    }

    private fun button(id: Int, text: String, onClick: () -> Unit) = Button(this).apply {
        this.id = id
        this.text = text
        isAllCaps = false
        setOnClickListener { onClick() }
    }

    private class LogAdapter : RecyclerView.Adapter<LogAdapter.VH>() {
        private var items: List<LifecycleLog.Entry> = emptyList()

        fun submit(newItems: List<LifecycleLog.Entry>) {
            items = newItems
            @Suppress("NotifyDataSetChanged") notifyDataSetChanged()
        }

        class VH(val text: TextView) : RecyclerView.ViewHolder(text)

        override fun onCreateViewHolder(parent: ViewGroup, viewType: Int) = VH(TextView(parent.context).apply {
            setPadding(8, 10, 8, 10)
            textSize = 12f
            typeface = Typeface.MONOSPACE
        })

        override fun getItemCount() = items.size

        override fun onBindViewHolder(holder: VH, position: Int) {
            val e = items[position]
            val head = if (e.layer == Layer.JOB) "${e.seq}.    ↳ JOB in ${e.source}" else "${e.seq}. [${e.layer}] ${e.source}"
            holder.text.text = "$head\n   ${e.event}" + if (e.detail.isNotEmpty()) ": ${e.detail}" else ""
            holder.text.setTextColor(
                when (e.layer) {
                    Layer.APP -> Color.rgb(198, 40, 40)
                    Layer.ACTIVITY -> Color.rgb(21, 101, 192)
                    Layer.FRAGMENT -> Color.rgb(106, 27, 154)
                    Layer.VIEW -> Color.rgb(46, 125, 50)
                    Layer.JOB -> Color.rgb(123, 31, 162)
                    Layer.STEP -> Color.rgb(230, 81, 0)
                }
            )
        }
    }
}
