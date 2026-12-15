/// The kind of movement the device is currently doing.
enum ActivityType {
  /// The device is in a car, bus, train or another vehicle.
  inVehicle,

  /// The device is on a bicycle.
  onBicycle,

  /// The user is running.
  running,

  /// The user is walking.
  walking,

  /// The device is not moving.
  still,

  /// The platform could not tell the activity.
  unknown,
}

/// How sure the platform is about an [ActivityEvent].
///
/// The order is used for comparison, from least to most sure.
enum ActivityConfidence {
  /// Low confidence.
  low,

  /// Medium confidence.
  medium,

  /// High confidence.
  high,
}

/// The state of the activity recognition permission.
enum ActivityPermission {
  /// The permission is granted.
  granted,

  /// The permission is not granted and can still be requested.
  denied,

  /// The permission is denied and can only be enabled from system settings.
  permanentlyDenied,
}

/// A single activity reported by the platform.
class ActivityEvent {
  /// Creates an activity event.
  const ActivityEvent({
    required this.type,
    required this.confidence,
    required this.timestamp,
  });

  /// Creates an event from the map the platform side sends.
  ///
  /// An unrecognized type becomes [ActivityType.unknown] and an unrecognized
  /// confidence becomes [ActivityConfidence.low].
  factory ActivityEvent.fromMap(Map<Object?, Object?> map) {
    return ActivityEvent(
      type:
          ActivityType.values.asNameMap()[map['type']] ?? ActivityType.unknown,
      confidence:
          ActivityConfidence.values.asNameMap()[map['confidence']] ??
          ActivityConfidence.low,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        map['timestamp'] as int,
        isUtc: true,
      ),
    );
  }

  /// The detected activity.
  final ActivityType type;

  /// How sure the platform is about [type].
  final ActivityConfidence confidence;

  /// When the activity was reported, in UTC.
  final DateTime timestamp;

  @override
  bool operator ==(Object other) =>
      other is ActivityEvent &&
      other.type == type &&
      other.confidence == confidence &&
      other.timestamp == timestamp;

  @override
  int get hashCode => Object.hash(type, confidence, timestamp);

  @override
  String toString() =>
      'ActivityEvent(type: ${type.name}, confidence: ${confidence.name}, '
      'timestamp: ${timestamp.toIso8601String()})';
}

/// Settings that apply to the whole plugin.
class ActivityRecognitionConfig {
  /// Creates a configuration.
  const ActivityRecognitionConfig({
    this.interval = const Duration(seconds: 10),
    this.minConfidence = ActivityConfidence.low,
  });

  /// How often Android should report activities. Ignored on iOS.
  final Duration interval;

  /// Events below this confidence are dropped.
  final ActivityConfidence minConfidence;

  @override
  bool operator ==(Object other) =>
      other is ActivityRecognitionConfig &&
      other.interval == interval &&
      other.minConfidence == minConfidence;

  @override
  int get hashCode => Object.hash(interval, minConfidence);

  @override
  String toString() =>
      'ActivityRecognitionConfig(interval: $interval, '
      'minConfidence: ${minConfidence.name})';
}
