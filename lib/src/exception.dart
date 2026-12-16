/// What went wrong in an [ActivityRecognitionException].
enum ActivityErrorCode {
  /// The device or platform does not support activity recognition, or the
  /// plugin is not registered with this Flutter engine.
  notAvailable,

  /// Listening started without the activity recognition permission.
  permissionDenied,

  /// `NSMotionUsageDescription` is missing from the iOS app's Info.plist.
  usageDescriptionMissing,

  /// No foreground Android activity was available to show the permission
  /// dialog.
  noActivity,

  /// The Play Services or Core Motion request failed.
  requestFailed,
}

/// The only error type of the plugin.
///
/// Methods throw it and the activity stream emits it as an error event.
class ActivityRecognitionException implements Exception {
  /// Creates an exception with a [code] and an optional platform [message].
  const ActivityRecognitionException(this.code, [this.message]);

  /// What went wrong.
  final ActivityErrorCode code;

  /// The platform's original error message, if any.
  final String? message;

  @override
  String toString() => message == null
      ? 'ActivityRecognitionException(${code.name})'
      : 'ActivityRecognitionException(${code.name}: $message)';
}
