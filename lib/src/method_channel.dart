import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'exception.dart';
import 'models.dart';
import 'platform_interface.dart';

/// The [ActivityRecognitionPlatform] that talks to native code over channels.
class MethodChannelActivityRecognition extends ActivityRecognitionPlatform {
  /// The channel for one-off calls.
  @visibleForTesting
  final methodChannel = const MethodChannel('motion_activity/methods');

  /// The channel that carries activity events.
  @visibleForTesting
  final eventChannel = const EventChannel('motion_activity/events');

  @override
  Future<bool> isAvailable() async {
    return await _invoke<bool>('isAvailable') ?? false;
  }

  @override
  Future<ActivityPermission> checkPermission() async {
    return _parsePermission(await _invoke<String>('checkPermission'));
  }

  @override
  Future<ActivityPermission> requestPermission() async {
    return _parsePermission(await _invoke<String>('requestPermission'));
  }

  @override
  Future<bool> openAppSettings() async {
    return await _invoke<bool>('openAppSettings') ?? false;
  }

  @override
  Future<void> setInterval(Duration interval) async {
    await _invoke<void>('setInterval', {'intervalMs': interval.inMilliseconds});
  }

  @override
  Stream<ActivityEvent> activityStream(Duration interval) {
    return eventChannel
        .receiveBroadcastStream({'intervalMs': interval.inMilliseconds})
        .map(_parseEvent)
        .transform(
          StreamTransformer.fromHandlers(
            handleError: (error, stackTrace, sink) {
              sink.addError(_toException(error), stackTrace);
            },
          ),
        );
  }

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await methodChannel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw _toException(error);
    } on MissingPluginException catch (error) {
      // The plugin is not registered with this engine, e.g. in a test.
      throw ActivityRecognitionException(
        ActivityErrorCode.notAvailable,
        error.message,
      );
    }
  }

  /// An unrecognized type becomes [ActivityType.unknown] and an unrecognized
  /// confidence becomes [ActivityConfidence.low]. Without a numeric timestamp
  /// the event cannot be read and a [FormatException] is thrown.
  static ActivityEvent _parseEvent(Object? event) {
    final map = event is Map ? event : const <Object?, Object?>{};
    final timestamp = map['timestamp'];
    if (timestamp is! num) {
      throw FormatException(
        'Unreadable activity event from the platform',
        event,
      );
    }
    return ActivityEvent(
      type:
          ActivityType.values.asNameMap()[map['type']] ?? ActivityType.unknown,
      confidence:
          ActivityConfidence.values.asNameMap()[map['confidence']] ??
          ActivityConfidence.low,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        timestamp.toInt(),
        isUtc: true,
      ),
    );
  }

  static ActivityPermission _parsePermission(String? value) {
    return ActivityPermission.values.asNameMap()[value] ??
        ActivityPermission.denied;
  }

  static ActivityRecognitionException _toException(Object error) {
    if (error is ActivityRecognitionException) return error;
    if (error is PlatformException) {
      return ActivityRecognitionException(
        ActivityErrorCode.values.asNameMap()[error.code] ??
            ActivityErrorCode.requestFailed,
        error.message,
      );
    }
    return ActivityRecognitionException(
      ActivityErrorCode.requestFailed,
      error.toString(),
    );
  }
}
