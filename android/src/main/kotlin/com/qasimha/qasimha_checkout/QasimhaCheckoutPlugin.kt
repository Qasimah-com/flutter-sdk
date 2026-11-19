package com.qasimha.qasimha_checkout

import android.app.Activity
import android.app.Application
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.Browser
import androidx.browser.customtabs.CustomTabsClient
import androidx.browser.customtabs.CustomTabsIntent
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/**
 * Opens the hosted checkout in a Custom Tab and hands every return URL to Dart, which decides
 * whether it belongs to the pending checkout. The Dart side owns matching and parsing.
 */
class QasimhaCheckoutPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler,
    PluginRegistry.NewIntentListener {

    private var channel: MethodChannel? = null
    private var binding: ActivityPluginBinding? = null
    private var session: Session? = null

    private inner class Session(
        var activity: Activity,
        val result: MethodChannel.Result,
    ) : Application.ActivityLifecycleCallbacks {
        var pausedSinceLaunch = false
        var hostResumed = true
        var deciding = 0
        var finished = false

        override fun onActivityPaused(a: Activity) {
            if (a !== activity) return
            pausedSinceLaunch = true
            hostResumed = false
        }

        override fun onActivityResumed(a: Activity) {
            if (a !== activity) return
            hostResumed = true
            if (pausedSinceLaunch && deciding == 0) endSession(this)
        }

        override fun onActivityCreated(a: Activity, savedInstanceState: Bundle?) {}
        override fun onActivityStarted(a: Activity) {}
        override fun onActivityStopped(a: Activity) {}
        override fun onActivitySaveInstanceState(a: Activity, outState: Bundle) {}
        override fun onActivityDestroyed(a: Activity) {}
    }

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        session?.let { endSession(it) }
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        this.binding = binding
        binding.addOnNewIntentListener(this)
        session?.activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() = detachActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        detachActivity()
        session?.let { endSession(it) }
    }

    private fun detachActivity() {
        binding?.removeOnNewIntentListener(this)
        binding = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> open(call, result)
            "close" -> {
                closePresentation()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onNewIntent(intent: Intent): Boolean {
        val uri = intent.data ?: return false
        if (session == null) return false
        deliver(uri) {}
        return false
    }

    private fun open(call: MethodCall, result: MethodChannel.Result) {
        val activity = binding?.activity
        if (activity == null) {
            result.error("no_activity", "The plugin is not attached to an Activity.", null)
            return
        }
        if (session != null) {
            result.error("busy", "A checkout is already in progress.", null)
            return
        }
        val url = call.argument<String>("url")?.let { Uri.parse(it) }
        if (url == null) {
            result.error("invalid_url", "url is required.", null)
            return
        }

        val tab = CustomTabsIntent.Builder()
            .setShowTitle(true)
            .setShareState(CustomTabsIntent.SHARE_STATE_OFF)
            .setUrlBarHidingEnabled(false)
            .setBookmarksButtonEnabled(false)
            .setDownloadButtonEnabled(false)
            .build()
        CustomTabsClient.getPackageName(activity, null)?.let { tab.intent.setPackage(it) }
        call.argument<String>("language")?.let { language ->
            tab.intent.putExtra(
                Browser.EXTRA_HEADERS,
                Bundle().apply { putString("Accept-Language", language) },
            )
        }
        tab.intent.putExtra(Intent.EXTRA_REFERRER, Uri.parse("android-app://" + activity.packageName))

        val s = Session(activity, result)
        activity.application.registerActivityLifecycleCallbacks(s)
        try {
            tab.launchUrl(activity, url)
        } catch (e: ActivityNotFoundException) {
            activity.application.unregisterActivityLifecycleCallbacks(s)
            result.error("no_browser", "No browser is available to open the checkout.", null)
            return
        }
        session = s
        current = this
    }

    private fun closePresentation() {
        val s = session ?: return
        if (s.finished) return
        if (s.hostResumed) {
            endSession(s)
            return
        }
        val intent = Intent(s.activity, s.activity.javaClass)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        s.activity.startActivity(intent)
    }

    private fun endSession(s: Session) {
        if (s.finished) return
        s.finished = true
        s.activity.application.unregisterActivityLifecycleCallbacks(s)
        if (session === s) session = null
        if (current === this) current = null
        s.result.success(null)
    }

    internal fun deliver(uri: Uri, onDecided: (Boolean) -> Unit): Boolean {
        val s = session ?: return false
        val ch = channel
        if (s.finished || ch == null) return false
        s.deciding++
        ch.invokeMethod(
            "onReturn",
            uri.toString(),
            object : MethodChannel.Result {
                override fun success(result: Any?) = decided(s, result == true, onDecided)
                override fun error(code: String, message: String?, details: Any?) =
                    decided(s, false, onDecided)
                override fun notImplemented() = decided(s, false, onDecided)
            },
        )
        return true
    }

    private fun decided(s: Session, matched: Boolean, onDecided: (Boolean) -> Unit) {
        s.deciding--
        if (matched) {
            closePresentation()
        } else if (s.deciding == 0 && s.hostResumed && s.pausedSinceLaunch) {
            endSession(s)
        }
        onDecided(matched)
    }

    companion object {
        private const val CHANNEL = "qasimha_checkout"

        @Volatile
        private var current: QasimhaCheckoutPlugin? = null

        /**
         * For host activities that receive the return link themselves (an App Link on an
         * activity that is not a FlutterActivity, for example). Returns whether a checkout
         * was waiting for it; Dart decides whether the link matches.
         */
        @JvmStatic
        fun handleReturn(uri: Uri): Boolean = current?.deliver(uri) {} ?: false

        internal fun deliverReturn(uri: Uri, onDecided: (Boolean) -> Unit): Boolean =
            current?.deliver(uri, onDecided) ?: false
    }
}
