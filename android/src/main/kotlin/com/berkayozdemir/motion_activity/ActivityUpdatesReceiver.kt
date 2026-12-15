package com.berkayozdemir.motion_activity

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import com.google.android.gms.location.ActivityRecognition
import com.google.android.gms.location.ActivityRecognitionResult
import java.util.concurrent.CopyOnWriteArraySet

/** Receives Play Services activity results and hands them to every listening engine. */
class ActivityUpdatesReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!ActivityRecognitionResult.hasResult(intent)) return
        val result = ActivityRecognitionResult.extractResult(intent) ?: return

        if (listeners.isEmpty()) {
            // The process was started by Play Services for a registration nobody listens to
            // anymore, for example after the app was swiped away. Remove it.
            removeUpdates(context)
            return
        }
        val event = ActivityMapper.toEvent(result) ?: return
        listeners.forEach { it(event) }
    }

    internal companion object {
        private const val REQUEST_CODE = 0x4D41

        /**
         * One entry per listening Flutter engine, called on the main thread.
         *
         * Play Services keeps a single registration for the app, so all engines share it.
         */
        private val listeners = CopyOnWriteArraySet<(Map<String, Any>) -> Unit>()

        fun addListener(listener: (Map<String, Any>) -> Unit) {
            listeners.add(listener)
        }

        /** Removes [listener] and returns true if no engine is listening anymore. */
        fun removeListener(listener: (Map<String, Any>) -> Unit): Boolean {
            listeners.remove(listener)
            return listeners.isEmpty()
        }

        /** The explicit intent Play Services delivers results to. */
        fun pendingIntent(context: Context): PendingIntent {
            val intent = Intent(context, ActivityUpdatesReceiver::class.java)
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            // Play Services adds the result to the intent, so it must be mutable.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                flags = flags or PendingIntent.FLAG_MUTABLE
            }
            return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
        }

        @SuppressLint("MissingPermission")
        fun removeUpdates(context: Context) {
            try {
                ActivityRecognition.getClient(context).removeActivityUpdates(pendingIntent(context))
            } catch (e: SecurityException) {
                // Without the permission there is nothing registered to remove.
            }
        }
    }
}
