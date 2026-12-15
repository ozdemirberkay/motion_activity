import 'package:flutter_test/flutter_test.dart';
import 'package:motion_activity/motion_activity.dart';
import 'package:motion_activity/motion_activity_platform_interface.dart';
import 'package:motion_activity/motion_activity_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockMotionActivityPlatform
    with MockPlatformInterfaceMixin
    implements MotionActivityPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final MotionActivityPlatform initialPlatform = MotionActivityPlatform.instance;

  test('$MethodChannelMotionActivity is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelMotionActivity>());
  });

  test('getPlatformVersion', () async {
    MotionActivity motionActivityPlugin = MotionActivity();
    MockMotionActivityPlatform fakePlatform = MockMotionActivityPlatform();
    MotionActivityPlatform.instance = fakePlatform;

    expect(await motionActivityPlugin.getPlatformVersion(), '42');
  });
}
