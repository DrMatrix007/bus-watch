package com.ofrihaviv.bus_watch

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    private val watchBridge by lazy { WatchBridge(this) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        watchBridge.start()
    }

    override fun onDestroy() {
        watchBridge.shutdown()
        super.onDestroy()
    }
}
