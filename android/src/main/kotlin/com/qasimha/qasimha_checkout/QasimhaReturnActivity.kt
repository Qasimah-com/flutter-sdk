package com.qasimha.qasimha_checkout

import android.app.Activity
import android.os.Bundle
import android.os.Handler
import android.os.Looper

/**
 * Target of the merchant's custom return scheme (`${qasimhaReturnScheme}`). Passes the URL to
 * the pending checkout and finishes; when Dart accepts it the plugin brings the host activity
 * back on top, which closes the Custom Tab.
 */
class QasimhaReturnActivity : Activity() {
    private val handler = Handler(Looper.getMainLooper())
    private val done = Runnable { if (!isFinishing) finish() }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uri = intent?.data
        val waiting = uri != null && QasimhaCheckoutPlugin.deliverReturn(uri) {
            handler.removeCallbacks(done)
            done.run()
        }
        if (!waiting) {
            finish()
            return
        }
        handler.postDelayed(done, DECISION_TIMEOUT_MS)
    }

    override fun onDestroy() {
        handler.removeCallbacks(done)
        super.onDestroy()
    }

    private companion object {
        const val DECISION_TIMEOUT_MS = 5_000L
    }
}
