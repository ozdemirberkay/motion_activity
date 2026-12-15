package com.berkayozdemir.motion_activity

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import com.google.android.gms.location.ActivityRecognition
import com.google.android.gms.location.ActivityRecognitionResult

/** Receives Play Services activity results and hands them to the listening plugin. */
class ActivityUpdatesReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!ActivityRecognitionResult.hasResult(intent)) return
        val result = ActivityRecognitionResult.extractResult(intent) ?: return

        val current = listener
        if (current == null) {
            // The process was started by Play Services for a registration nobody listens to
            // anymore, for example after the app was swiped away. Remove it.
            removeUpdates(context)
            return
        }
        ActivityMapper.toEvent(result)?.let(current)
    }

    internal companion object {
        private const val REQUEST_CODE = 0x4D41

        /** Receives events on the main thread. Set while the plugin is listening. */
        @Volatile
        var listener: ((Map<String, Any>) -> Unit)? = null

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
