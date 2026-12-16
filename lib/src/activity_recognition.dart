import 'dart:async';

import 'package:flutter/foundation.dart';

import 'exception.dart';
import 'models.dart';
import 'platform_interface.dart';

/// Reports the user's current activity on Android and iOS.
///
/// On other platforms nothing reaches native code: [isAvailable] returns
/// false and [activityStream] fails with [ActivityErrorCode.notAvailable].
class ActivityRecognition {
  ActivityRecognition._();

  /// The single instance of the plugin.
  static final ActivityRecognition instance = ActivityRecognition._();

  ActivityRecognitionConfig _config = const ActivityRecognitionConfig();
  ActivityEvent? _lastActivity;
  StreamController<ActivityEvent>? _controller;
  Future<ActivityPermission>? _pendingRequest;

  ActivityRecognitionPlatform get _platform =>
      ActivityRecognitionPlatform.instance;

  bool get _isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Whether the device supports activity recognition.
  Future<bool> isAvailable() async {
    if (!_isSupported) return false;
    return _platform.isAvailable();
  }

  /// Reads the permission state without showing a dialog.
  Future<ActivityPermission> checkPermission() async {
    if (!_isSupported) return ActivityPermission.denied;
    return _platform.checkPermission();
  }

  /// Shows the system permission dialog if needed and returns the result.
  ///
  /// A call made while another one is in progress gets the same result.
  Future<ActivityPermission> requestPermission() {
    if (!_isSupported) return Future.value(ActivityPermission.denied);
    return _pendingRequest ??= _platform.requestPermission().whenComplete(
      () => _pendingRequest = null,
    );
  }

  /// Opens the app's page in system settings. Returns false if it could not.
  Future<bool> openAppSettings() async {
    if (!_isSupported) return false;
    return _platform.openAppSettings();
  }

  /// Applies [config] to all listeners.
  ///
  /// While the stream is listened to on Android, the new interval is sent to
  /// the platform at once. If that fails, the previous configuration stays in
  /// effect and the error is rethrown.
  /// Throws an [ArgumentError] if the interval is negative.
  Future<void> configure(ActivityRecognitionConfig config) async {
    if (config.interval.isNegative) {
      throw ArgumentError.value(
        config.interval,
        'config.interval',
        'must not be negative',
      );
    }
    final previous = _config;
    _config = config;
    if (config.interval != previous.interval &&
        (_controller?.hasListener ?? false)) {
      try {
        await _platform.setInterval(config.interval);
      } catch (_) {
        // Stay in step with native, so retrying the same config sends it again.
        if (identical(_config, config)) _config = previous;
        rethrow;
      }
    }
  }

  /// The detected activities, at every confidence.
  ///
  /// To keep only sure ones, filter the stream:
  /// `activityStream.where((e) => e.confidence >= ActivityConfidence.medium)`.
  ///
  /// The first listener starts native updates and the last one to cancel
  /// stops them. Every error is an [ActivityRecognitionException] and closes
  /// the stream. To restart, read [activityStream] again and listen to it; a
  /// stream obtained before the error stays closed.
  Stream<ActivityEvent> get activityStream {
    if (!_isSupported) {
      return Stream.error(
        const ActivityRecognitionException(ActivityErrorCode.notAvailable),
      );
    }
    return (_controller ??= _createController()).stream;
  }

  /// The last event received in this process, or null.
  ActivityEvent? get lastActivity => _lastActivity;

  StreamController<ActivityEvent> _createController() {
    late final StreamController<ActivityEvent> controller;
    StreamSubscription<ActivityEvent>? subscription;

    Future<void> stop() async {
      final current = subscription;
      subscription = null;
      await current?.cancel();
    }

    void close() {
      if (identical(_controller, controller)) _controller = null;
      stop();
      controller.close();
    }

    controller = StreamController<ActivityEvent>.broadcast(
      onListen: () {
        subscription = _platform
            .activityStream(_config.interval)
            .listen(
              (event) {
                _lastActivity = event;
                controller.add(event);
              },
              onError: (Object error, StackTrace stackTrace) {
                controller.addError(error, stackTrace);
                close();
              },
              onDone: close,
            );
      },
      onCancel: stop,
    );
    return controller;
  }
}
