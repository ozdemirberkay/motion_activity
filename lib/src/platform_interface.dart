import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'method_channel.dart';
import 'models.dart';

/// The contract between the Dart API and the platform implementation.
///
/// Errors must be reported as `ActivityRecognitionException`.
abstract class ActivityRecognitionPlatform extends PlatformInterface {
  /// Creates a platform implementation.
  ActivityRecognitionPlatform() : super(token: _token);

  static final Object _token = Object();

  static ActivityRecognitionPlatform _instance =
      MethodChannelActivityRecognition();

  /// The implementation in use. Defaults to [MethodChannelActivityRecognition].
  static ActivityRecognitionPlatform get instance => _instance;

  /// Replaces the implementation, for example with a fake in tests.
  static set instance(ActivityRecognitionPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Whether the device supports activity recognition.
  Future<bool> isAvailable() {
    throw UnimplementedError('isAvailable() has not been implemented.');
  }

  /// Reads the permission state without showing a dialog.
  Future<ActivityPermission> checkPermission() {
    throw UnimplementedError('checkPermission() has not been implemented.');
  }

  /// Shows the system permission dialog if needed and returns the result.
  Future<ActivityPermission> requestPermission() {
    throw UnimplementedError('requestPermission() has not been implemented.');
  }

  /// Opens the app's page in system settings.
  Future<bool> openAppSettings() {
    throw UnimplementedError('openAppSettings() has not been implemented.');
  }

  /// Changes the update interval while activities are being listened to.
  Future<void> setInterval(Duration interval) {
    throw UnimplementedError('setInterval() has not been implemented.');
  }

  /// Starts native updates with [interval] on listen and stops them on cancel.
  ///
  /// Events are not filtered.
  Stream<ActivityEvent> activityStream(Duration interval) {
    throw UnimplementedError('activityStream() has not been implemented.');
  }
}
