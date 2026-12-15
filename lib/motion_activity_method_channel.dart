import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'motion_activity_platform_interface.dart';

/// An implementation of [MotionActivityPlatform] that uses method channels.
class MethodChannelMotionActivity extends MotionActivityPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('motion_activity');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }
}
