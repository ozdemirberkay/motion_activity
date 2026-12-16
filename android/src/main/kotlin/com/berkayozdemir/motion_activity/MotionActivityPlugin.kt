package com.berkayozdemir.motion_activity

import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.location.ActivityRecognition
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/** Connects the Dart API to Play Services activity recognition. */
class MotionActivityPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler,
    ActivityAware,
    PluginRegistry.RequestPermissionsResultListener {

    private lateinit var context: Context
    private lateinit var permissionManager: PermissionManager
    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel

    private var activityBinding: ActivityPluginBinding? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var eventSink: EventChannel.EventSink? = null
    private var intervalMs = DEFAULT_INTERVAL_MS
    private val onEvent: (Map<String, Any>) -> Unit = { eventSink?.success(it) }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        permissionManager = PermissionManager(context)
        methodChannel = MethodChannel(binding.binaryMessenger, "motion_activity/methods")
        methodChannel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "motion_activity/events")
        eventChannel.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        stopUpdates()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(isPlayServicesAvailable())
            "checkPermission" -> result.success(permissionManager.status(activityBinding?.activity))
            "requestPermission" -> requestPermission(result)
            "openAppSettings" -> result.success(openAppSettings())
            "setInterval" -> {
                call.argument<Number>("intervalMs")?.let { intervalMs = it.toLong() }
                if (eventSink != null) requestUpdates()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        ((arguments as? Map<*, *>)?.get("intervalMs") as? Number)?.let { intervalMs = it.toLong() }
        when {
            !isPlayServicesAvailable() ->
                fail(events, "notAvailable", "Google Play services is not available.")
            !permissionManager.isGranted() ->
                fail(events, "permissionDenied", "ACTIVITY_RECOGNITION permission is not granted.")
            else -> {
                eventSink = events
                ActivityUpdatesReceiver.addListener(onEvent)
                requestUpdates()
            }
        }
    }

    override fun onCancel(arguments: Any?) {
        stopUpdates()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        detachActivity()
    }

    override fun onDetachedFromActivity() {
        detachActivity()
        // The dialog can no longer report back; don't leave Dart waiting.
        completePermissionRequest()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != PermissionManager.REQUEST_CODE) return false
        // Empty results mean the request was interrupted before the user answered.
        if (grantResults.isNotEmpty()) permissionManager.markRequested()
        completePermissionRequest()
        return true
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (permissionManager.isGranted()) {
            result.success("granted")
            return
        }
        val activity = activityBinding?.activity
        if (activity == null) {
            result.error("noActivity", "No foreground activity to show the permission dialog.", null)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("requestFailed", "A permission request is already in progress.", null)
            return
        }
        pendingPermissionResult = result
        permissionManager.request(activity)
    }

    private fun completePermissionRequest() {
        val result = pendingPermissionResult ?: return
        pendingPermissionResult = null
        result.success(permissionManager.status(activityBinding?.activity))
    }

    private fun detachActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding = null
    }

    private fun openAppSettings(): Boolean {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", context.packageName, null),
        )
        return try {
            val activity = activityBinding?.activity
            if (activity != null) {
                activity.startActivity(intent)
            } else {
                context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    private fun isPlayServicesAvailable(): Boolean =
        GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context) ==
            ConnectionResult.SUCCESS

    /** Starts updates, or replaces the running request with the current interval. */
    @SuppressLint("MissingPermission")
    private fun requestUpdates() {
        val sink = eventSink ?: return
        val task = try {
            ActivityRecognition.getClient(context)
                .requestActivityUpdates(intervalMs, ActivityUpdatesReceiver.pendingIntent(context))
        } catch (e: SecurityException) {
            stopUpdates()
            fail(sink, "permissionDenied", e.message)
            return
        }
        task.addOnFailureListener { error ->
            if (eventSink !== sink) return@addOnFailureListener
            stopUpdates()
            fail(sink, "requestFailed", error.message)
        }
    }

    private fun stopUpdates() {
        if (eventSink == null) return
        eventSink = null
        // Other engines may still be listening to the shared registration.
        if (ActivityUpdatesReceiver.removeListener(onEvent)) {
            ActivityUpdatesReceiver.removeUpdates(context)
        }
    }

    /** Reports a terminal error to Dart. Errors from onListen itself would not reach the stream. */
    private fun fail(sink: EventChannel.EventSink, code: String, message: String?) {
        sink.error(code, message, null)
        sink.endOfStream()
    }

    private companion object {
        const val DEFAULT_INTERVAL_MS = 10_000L
    }
}
