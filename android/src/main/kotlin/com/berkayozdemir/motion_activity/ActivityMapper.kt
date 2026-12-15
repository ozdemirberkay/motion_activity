package com.berkayozdemir.motion_activity

import com.google.android.gms.location.ActivityRecognitionResult
import com.google.android.gms.location.DetectedActivity

/** Turns a Play Services result into the event map sent to Dart. */
internal object ActivityMapper {
    /** Returns the event map, or null if there is nothing to report. */
    fun toEvent(result: ActivityRecognitionResult): Map<String, Any>? {
        val activities = result.probableActivities.map { it.type to it.confidence }
        val (type, confidence) = select(activities) ?: return null
        return mapOf(
            "type" to type,
            "confidence" to confidenceName(confidence),
            "timestamp" to result.time,
        )
    }

    /**
     * Picks the most likely activity from (DetectedActivity type, confidence) pairs.
     *
     * TILTING is ignored. ON_FOOT is resolved to walking or running.
     * Returns the Dart type name and the confidence, or null if nothing is left.
     */
    fun select(activities: List<Pair<Int, Int>>): Pair<String, Int>? {
        val top = activities
            .filter { it.first != DetectedActivity.TILTING }
            .maxByOrNull { it.second } ?: return null
        val type = when (top.first) {
            DetectedActivity.IN_VEHICLE -> "inVehicle"
            DetectedActivity.ON_BICYCLE -> "onBicycle"
            DetectedActivity.RUNNING -> "running"
            DetectedActivity.WALKING -> "walking"
            DetectedActivity.ON_FOOT -> resolveOnFoot(activities)
            DetectedActivity.STILL -> "still"
            else -> "unknown"
        }
        return type to top.second
    }

    /** Maps a 0-100 confidence to the Dart confidence name. */
    fun confidenceName(confidence: Int): String = when {
        confidence >= 80 -> "high"
        confidence >= 50 -> "medium"
        else -> "low"
    }

    private fun resolveOnFoot(activities: List<Pair<Int, Int>>): String {
        val walking = activities.firstOrNull { it.first == DetectedActivity.WALKING }?.second
        val running = activities.firstOrNull { it.first == DetectedActivity.RUNNING }?.second
        return if (running != null && (walking == null || running > walking)) "running" else "walking"
    }
}
