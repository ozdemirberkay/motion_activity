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
/// Values compare from least to most sure, so
/// `event.confidence >= ActivityConfidence.medium` keeps medium and high.
enum ActivityConfidence {
  /// Low confidence.
  low,

  /// Medium confidence.
  medium,

  /// High confidence.
  high;

  /// Whether this is less sure than [other].
  bool operator <(ActivityConfidence other) => index < other.index;

  /// Whether this is at most as sure as [other].
  bool operator <=(ActivityConfidence other) => index <= other.index;

  /// Whether this is more sure than [other].
  bool operator >(ActivityConfidence other) => index > other.index;

  /// Whether this is at least as sure as [other].
  bool operator >=(ActivityConfidence other) => index >= other.index;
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
  });

  /// How often Android should report activities. Ignored on iOS.
  final Duration interval;

  @override
  bool operator ==(Object other) =>
      other is ActivityRecognitionConfig && other.interval == interval;

  @override
  int get hashCode => interval.hashCode;

  @override
  String toString() => 'ActivityRecognitionConfig(interval: $interval)';
}
