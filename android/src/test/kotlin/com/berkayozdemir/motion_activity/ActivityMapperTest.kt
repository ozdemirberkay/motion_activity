package com.berkayozdemir.motion_activity

import com.google.android.gms.location.ActivityRecognitionResult
import com.google.android.gms.location.DetectedActivity
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/*
 * Run with `./gradlew :motion_activity:testDebugUnitTest` in `example/android/`.
 */
internal class ActivityMapperTest {
    @Test
    fun select_returnsNullWithoutActivities() {
        assertNull(ActivityMapper.select(emptyList()))
    }

    @Test
    fun select_returnsNullWhenOnlyTiltingIsLeft() {
        assertNull(ActivityMapper.select(listOf(DetectedActivity.TILTING to 100)))
    }

    @Test
    fun select_mapsEveryTypeToItsDartName() {
        val expected = mapOf(
            DetectedActivity.IN_VEHICLE to "inVehicle",
            DetectedActivity.ON_BICYCLE to "onBicycle",
            DetectedActivity.RUNNING to "running",
            DetectedActivity.WALKING to "walking",
            DetectedActivity.STILL to "still",
            DetectedActivity.UNKNOWN to "unknown",
        )
        for ((type, name) in expected) {
            assertEquals(name to 70, ActivityMapper.select(listOf(type to 70)), "type $type")
        }
    }

    @Test
    fun select_picksTheMostLikelyActivity() {
        val activities = listOf(
            DetectedActivity.STILL to 20,
            DetectedActivity.IN_VEHICLE to 75,
            DetectedActivity.ON_BICYCLE to 5,
        )
        assertEquals("inVehicle" to 75, ActivityMapper.select(activities))
    }

    @Test
    fun select_ignoresTiltingEvenWhenItIsMostLikely() {
        val activities = listOf(DetectedActivity.TILTING to 90, DetectedActivity.STILL to 60)
        assertEquals("still" to 60, ActivityMapper.select(activities))
    }

    @Test
    fun select_resolvesOnFootToRunningWhenRunningIsMoreLikely() {
        val activities = listOf(
            DetectedActivity.ON_FOOT to 80,
            DetectedActivity.WALKING to 20,
            DetectedActivity.RUNNING to 60,
        )
        assertEquals("running" to 80, ActivityMapper.select(activities))
    }

    @Test
    fun select_resolvesOnFootToRunningWhenOnlyRunningIsListed() {
        val activities = listOf(DetectedActivity.ON_FOOT to 80, DetectedActivity.RUNNING to 10)
        assertEquals("running" to 80, ActivityMapper.select(activities))
    }

    @Test
    fun select_resolvesOnFootToWalkingOnATieOrWithoutDetail() {
        val tie = listOf(
            DetectedActivity.ON_FOOT to 80,
            DetectedActivity.WALKING to 30,
            DetectedActivity.RUNNING to 30,
        )
        assertEquals("walking" to 80, ActivityMapper.select(tie))
        assertEquals("walking" to 80, ActivityMapper.select(listOf(DetectedActivity.ON_FOOT to 80)))
    }

    @Test
    fun confidenceName_usesTheDocumentedThresholds() {
        val expected = mapOf(
            0 to "low",
            49 to "low",
            50 to "medium",
            79 to "medium",
            80 to "high",
            100 to "high",
        )
        for ((confidence, name) in expected) {
            assertEquals(name, ActivityMapper.confidenceName(confidence), "confidence $confidence")
        }
    }

    @Test
    fun toEvent_buildsTheMapSentToDart() {
        val result = ActivityRecognitionResult(
            listOf(DetectedActivity(DetectedActivity.WALKING, 75)),
            1_700_000_000_000L,
            1_000L, // Play services requires a positive elapsed realtime.
        )
        assertEquals(
            mapOf<String, Any>(
                "type" to "walking",
                "confidence" to "medium",
                "timestamp" to 1_700_000_000_000L,
            ),
            ActivityMapper.toEvent(result),
        )
    }

    @Test
    fun toEvent_returnsNullWhenThereIsNothingToReport() {
        val result = ActivityRecognitionResult(
            listOf(DetectedActivity(DetectedActivity.TILTING, 100)),
            1_700_000_000_000L,
            1_000L, // Play services requires a positive elapsed realtime.
        )
        assertNull(ActivityMapper.toEvent(result))
    }
}
