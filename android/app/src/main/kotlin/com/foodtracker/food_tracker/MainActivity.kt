package com.foodtracker.food_tracker

import android.content.ComponentCallbacks2
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {
    private var memoryEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "food_tracker/memory_events",
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    memoryEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    memoryEventSink = null
                }
            },
        )
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)

        if (level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW) {
            emitLowMemorySignal("trim_memory_$level")
        }
    }

    override fun onLowMemory() {
        super.onLowMemory()
        emitLowMemorySignal("on_low_memory")
    }

    private fun emitLowMemorySignal(source: String) {
        val sink = memoryEventSink ?: return
        Handler(Looper.getMainLooper()).post {
            sink.success(source)
        }
    }
}
