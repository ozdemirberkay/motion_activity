import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'motion_activity_method_channel.dart';

abstract class MotionActivityPlatform extends PlatformInterface {
  /// Constructs a MotionActivityPlatform.
  MotionActivityPlatform() : super(token: _token);

  static final Object _token = Object();

  static MotionActivityPlatform _instance = MethodChannelMotionActivity();

  /// The default instance of [MotionActivityPlatform] to use.
  ///
  /// Defaults to [MethodChannelMotionActivity].
  static MotionActivityPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [MotionActivityPlatform] when
  /// they register themselves.
  static set instance(MotionActivityPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
