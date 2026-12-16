import 'package:flutter_test/flutter_test.dart';
import 'package:motion_activity/motion_activity_platform_interface.dart';
import 'package:motion_activity/src/method_channel.dart';

class EmptyPlatform extends ActivityRecognitionPlatform {}

class ImplementingPlatform implements ActivityRecognitionPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('the method channel implementation is the default', () {
    expect(
      ActivityRecognitionPlatform.instance,
      isA<MethodChannelActivityRecognition>(),
    );
  });

  test('a platform that overrides nothing throws UnimplementedError', () {
    final platform = EmptyPlatform();

    expect(platform.isAvailable, throwsUnimplementedError);
    expect(platform.checkPermission, throwsUnimplementedError);
    expect(platform.requestPermission, throwsUnimplementedError);
    expect(platform.openAppSettings, throwsUnimplementedError);
    expect(() => platform.setInterval(Duration.zero), throwsUnimplementedError);
    expect(
      () => platform.activityStream(Duration.zero),
      throwsUnimplementedError,
    );
  });

  test('a platform must extend the interface, not implement it', () {
    expect(
      () => ActivityRecognitionPlatform.instance = ImplementingPlatform(),
      throwsA(isA<AssertionError>()),
    );
  });
}
