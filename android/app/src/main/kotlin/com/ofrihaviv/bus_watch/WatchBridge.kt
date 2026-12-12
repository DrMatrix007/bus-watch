package com.ofrihaviv.bus_watch

import android.content.Context
import android.net.Uri
import android.os.Build
import android.util.Log
import com.garmin.android.connectiq.ConnectIQ
import com.garmin.android.connectiq.IQApp
import com.garmin.android.connectiq.IQDevice
import org.json.JSONObject
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import kotlin.concurrent.thread

private const val TAG = "BusWatchBridge"
private const val APP_ID = "274bc8fd236846eda7f4ee8e418d716d"
private const val USE_BINDER_SERVICE = false
private const val HTTP_PORT = 8766

class WatchBridge(private val context: Context) {
    // Emulators talk to the Connect IQ simulator over adb instead of Bluetooth.
    private val tethered = Build.HARDWARE == "ranchu"
    private val connectIQ = ConnectIQ.getInstance(
        context,
        if (tethered) ConnectIQ.IQConnectType.TETHERED else ConnectIQ.IQConnectType.WIRELESS,
    )
    private val app = IQApp(APP_ID)
    // Tethered mode delivers simulator messages with an empty application id.
    private val listenApp = if (tethered) IQApp("") else app
    private val server = ServerSocket()

    private val appListener = ConnectIQ.IQApplicationEventListener { device, from, messages, status ->
        Log.i(TAG, "received from ${device.friendlyName} app ${from.applicationId}: $status $messages")
        messages?.filterIsInstance<Map<*, *>>()
            ?.filter { it["type"] == "ping" }
            ?.forEach { reply(device, it["id"] as Int, it["size"] as Int) }
    }

    fun start() {
        server.bind(InetSocketAddress("127.0.0.1", HTTP_PORT))
        thread { serve() }
        Log.i(TAG, "initialize, binder service: $USE_BINDER_SERVICE")
        connectIQ.initialize(context, true, object : ConnectIQ.ConnectIQListener {
            override fun onSdkReady() {
                Log.i(TAG, "SDK ready")
                register()
            }

            override fun onInitializeError(status: ConnectIQ.IQSdkErrorStatus) {
                Log.e(TAG, "initialize error: $status")
            }

            override fun onSdkShutDown() {
                Log.i(TAG, "SDK shut down")
            }
        })
    }

    fun shutdown() {
        Log.i(TAG, "shutdown")
        server.close()
        connectIQ.shutdown(context)
    }

    private fun register() {
        if (USE_BINDER_SERVICE) {
            connectIQ.registerAppToUseBinderService(APP_ID)
            connectIQ.registerForAppEvents(appListener)
        }
        val devices = connectIQ.knownDevices
        Log.i(TAG, "known devices: ${devices.size}")
        devices.forEach { device ->
            Log.i(TAG, "device ${device.friendlyName} ${device.deviceIdentifier}: ${connectIQ.getDeviceStatus(device)}")
            connectIQ.registerForDeviceEvents(device) { changed, status ->
                Log.i(TAG, "device ${changed.friendlyName} status: $status")
            }
            // Informational only; throws in tethered mode until the simulator connects.
            runCatching { logApplicationInfo(device) }
                .onFailure { Log.w(TAG, "application info unavailable: ${it.message}") }
            if (!USE_BINDER_SERVICE) {
                connectIQ.registerForAppEvents(device, listenApp, appListener)
            }
        }
    }

    private fun logApplicationInfo(device: IQDevice) {
        connectIQ.getApplicationInfo(APP_ID, device, object : ConnectIQ.IQApplicationInfoListener {
            override fun onApplicationInfoReceived(info: IQApp) {
                Log.i(TAG, "app on ${device.friendlyName}: ${info.status} version ${info.version()}")
            }

            override fun onApplicationNotInstalled(applicationId: String) {
                Log.i(TAG, "app not installed on ${device.friendlyName}: $applicationId")
            }
        })
    }

    private fun reply(device: IQDevice, id: Int, size: Int) {
        send(device, "pong $id size $size", pong(id, size))
    }

    private fun pong(id: Int, size: Int) = mapOf("id" to id, "type" to "pong", "pad" to "x".repeat(size))

    private fun serve() {
        while (!server.isClosed) {
            runCatching { server.accept().use(::answer) }
                .onFailure { Log.w(TAG, "http request failed: ${it.message}") }
        }
    }

    private fun answer(client: Socket) {
        client.soTimeout = 5_000
        val reader = client.getInputStream().bufferedReader()
        val uri = Uri.parse(reader.readLine().split(" ")[1])
        while (!reader.readLine().isNullOrEmpty()) Unit
        val id = uri.getQueryParameter("id")!!.toInt()
        val size = uri.getQueryParameter("size")!!.toInt()
        Log.i(TAG, "http ping $id size $size")
        val body = JSONObject(pong(id, size)).toString().toByteArray()
        val head = "HTTP/1.1 200 OK\r\n" +
            "Content-Type: application/json\r\n" +
            "Content-Length: ${body.size}\r\n" +
            "Connection: close\r\n\r\n"
        client.getOutputStream().write(head.toByteArray() + body)
    }

    private fun send(device: IQDevice, label: String, message: Map<String, Any>) {
        Log.i(TAG, "sending $label")
        // Off the main thread: tethered mode writes to its socket on the caller's thread.
        thread {
            connectIQ.sendMessage(device, app, message) { _, _, status ->
                Log.i(TAG, "send status $label: $status")
            }
        }
    }
}
