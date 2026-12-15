package com.berkayozdemir.motion_activity

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat

/** Reads the ACTIVITY_RECOGNITION permission and remembers whether it was requested. */
internal class PermissionManager(private val context: Context) {
    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** True if updates can be requested. Before Android 10 the permission is granted at install. */
    fun isGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return true
        return ContextCompat.checkSelfPermission(context, PERMISSION) ==
            PackageManager.PERMISSION_GRANTED
    }

    /**
     * Returns "granted", "denied" or "permanentlyDenied".
     *
     * Android cannot tell "never asked" from "denied forever", so a stored flag tells
     * them apart. Without an [activity] the rationale is unknown and "denied" is returned.
     */
    fun status(activity: Activity?): String {
        if (isGranted()) return "granted"
        if (!prefs.getBoolean(KEY_REQUESTED, false) || activity == null) return "denied"
        return if (ActivityCompat.shouldShowRequestPermissionRationale(activity, PERMISSION)) {
            "denied"
        } else {
            "permanentlyDenied"
        }
    }

    /** Shows the system dialog. The result arrives in the activity's permission callback. */
    fun request(activity: Activity) {
        ActivityCompat.requestPermissions(activity, arrayOf(PERMISSION), REQUEST_CODE)
    }

    /** Remembers that the dialog was shown at least once. */
    fun markRequested() {
        prefs.edit().putBoolean(KEY_REQUESTED, true).apply()
    }

    companion object {
        const val REQUEST_CODE = 0x4D41
        private const val PERMISSION = Manifest.permission.ACTIVITY_RECOGNITION
        private const val PREFS_NAME = "motion_activity"
        private const val KEY_REQUESTED = "permission_requested"
    }
}
