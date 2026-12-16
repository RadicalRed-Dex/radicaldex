package com.vadn.radicaldex

import android.os.Build
import android.os.Bundle
import android.os.Process
import android.os.SystemClock
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    // Startup measurement for benchmarks. Release builds ignore the intent
    // extra: res/values/startup_trace.xml turns it off, and only the debug and
    // profile resources turn it on.
    private val measureStartup by lazy {
        resources.getBoolean(R.bool.startup_trace_allowed) &&
            intent.getBooleanExtra("radicaldex_startup_trace", false)
    }
    private var channel: MethodChannel? = null
    private var originUs = 0L
    private var activityStartUs = 0L
    private var flutterVisible = false
    private var readyPage: String? = null
    private var reportScheduled = false

    override fun onCreate(savedInstanceState: Bundle?) {
        val startUs = nowUs()
        if (measureStartup) {
            activityStartUs = startUs
            originUs = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                Process.getStartElapsedRealtime() * 1000
            } else {
                startUs
            }
        }
        super.onCreate(savedInstanceState)
        if (measureStartup) {
            mark("activity.begin", startUs)
            span("activity.on_create", startUs, nowUs())
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        val startUs = nowUs()
        super.configureFlutterEngine(flutterEngine)
        if (!measureStartup) return

        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.vadn.radicaldex/startup_trace",
        ).also { methodChannel ->
            methodChannel.setMethodCallHandler { call, result ->
                if (call.method != "contentReady") {
                    result.notImplemented()
                } else {
                    val receivedUs = nowUs()
                    val page = call.argument<String>("page") ?: "pokedex"
                    val dartElapsedUs = call.argument<Number>("dart_elapsed_us")?.toLong()
                    if (dartElapsedUs != null) {
                        val estimatedDartMainUs =
                            (receivedUs - dartElapsedUs).coerceAtLeast(activityStartUs)
                        span("activity_to_dart_main_estimate", activityStartUs, estimatedDartMainUs)
                    }
                    mark("$page.dart_signal_received", receivedUs)
                    readyPage = page
                    reportWhenReady()
                    result.success(intent.getStringExtra("radicaldex_startup_switch"))
                }
            }
        }
        span("activity.configure_engine", startUs, nowUs())
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onFlutterUiDisplayed() {
        if (!measureStartup) {
            super.onFlutterUiDisplayed()
            return
        }
        // FlutterActivity normally reports fully drawn on this first frame.
        // In a measurement run, report the selected page's first content.
        if (!flutterVisible) mark("flutter.first_ui_displayed", nowUs())
        flutterVisible = true
        reportWhenReady()
    }

    private fun reportWhenReady() {
        val page = readyPage ?: return
        if (!flutterVisible || reportScheduled) return
        reportScheduled = true
        window.decorView.postOnAnimation {
            if (!isFinishing && !isDestroyed) {
                reportFullyDrawn()
                mark("$page.report_fully_drawn", nowUs())
            }
        }
    }

    private fun nowUs(): Long = SystemClock.elapsedRealtimeNanos() / 1000

    private fun mark(name: String, timeUs: Long) = record(name, timeUs, 0, true)

    private fun span(name: String, startUs: Long, endUs: Long) =
        record(name, startUs, endUs - startUs, false)

    private fun record(name: String, startUs: Long, durationUs: Long, milestone: Boolean) {
        val phase = JSONObject()
            .put("scope", "android")
            .put("name", name)
            .put("start_us", startUs - originUs)
            .put("duration_us", durationUs)
            .put("milestone", milestone)
        Log.i("RadicalDexStartup", "RDX_STARTUP $phase")
    }
}
