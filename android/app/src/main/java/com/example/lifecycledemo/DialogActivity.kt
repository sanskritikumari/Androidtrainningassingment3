package com.example.lifecycledemo

import android.os.Bundle
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Dialog-themed Activity. Because it does not cover the whole screen,
 * MainActivity behind it receives onPause() but NOT onStop().
 */
class DialogActivity : LoggingActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(48, 32, 48, 32)
            addView(TextView(context).apply {
                text = "MainActivity is still visible behind me,\nso it is only PAUSED, not STOPPED."
                textSize = 16f
            })
            addView(Button(context).apply {
                id = R.id.btn_close_dialog
                text = "Close"
                setOnClickListener { finish() }
            })
        })
    }
}
