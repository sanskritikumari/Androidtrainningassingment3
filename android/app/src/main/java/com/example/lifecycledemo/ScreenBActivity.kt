package com.example.lifecycledemo

import android.os.Bundle
import android.widget.FrameLayout
import androidx.fragment.app.commit

/** Screen B: an Activity hosting a Fragment, whose view contains a custom View. */
class ScreenBActivity : LoggingActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        supportActionBar?.setDisplayHomeAsUpEnabled(true)
        setContentView(FrameLayout(this).apply { id = R.id.fragment_container })
        if (savedInstanceState == null) {
            supportFragmentManager.commit {
                replace(R.id.fragment_container, LifecycleFragment())
            }
        }
    }

    override fun onSupportNavigateUp(): Boolean {
        finish()
        return true
    }
}
