import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_activity/motion_activity.dart';
import 'package:motion_activity/motion_activity_platform_interface.dart';

/// Behaves like the method channel implementation: every listen gets a new
/// single-subscription stream, and cancelling it stops native updates.
class FakePlatform extends ActivityRecognitionPlatform {
  final listenIntervals = <Duration>[];
  final setIntervals = <Duration>[];
  int nativeStops = 0;
  StreamController<ActivityEvent>? native;
  Object? setIntervalError;

  int calls = 0;
  bool available = true;
  ActivityPermission permission = ActivityPermission.denied;
  bool settingsOpened = true;
  int requestCount = 0;
  Completer<ActivityPermission> requestResult = Completer();

  @override
  Future<bool> isAvailable() async {
    calls++;
    return available;
  }

  @override
  Future<ActivityPermission> checkPermission() async {
    calls++;
    return permission;
  }

  @override
  Future<ActivityPermission> requestPermission() {
    calls++;
    requestCount++;
    return requestResult.future;
  }

  @override
  Future<bool> openAppSettings() async {
    calls++;
    return settingsOpened;
  }

  @override
  Future<void> setInterval(Duration interval) async {
    setIntervals.add(interval);
    final error = setIntervalError;
    if (error != null) throw error;
  }

  @override
  Stream<ActivityEvent> activityStream(Duration interval) {
    listenIntervals.add(interval);
    final controller = StreamController<ActivityEvent>(
      onCancel: () => nativeStops++,
    );
    native = controller;
    return controller.stream;
  }
}

ActivityEvent event(
  ActivityType type, [
  ActivityConfidence confidence = ActivityConfidence.high,
  int second = 0,
]) => ActivityEvent(
  type: type,
  confidence: confidence,
  timestamp: DateTime.utc(2026, 1, 1, 0, 0, second),
);

void main() {
  final recognition = ActivityRecognition.instance;
  late FakePlatform fake;

  setUp(() async {
    fake = FakePlatform();
    ActivityRecognitionPlatform.instance = fake;
    // The instance is shared by all tests; start each one from the defaults.
    await recognition.configure(const ActivityRecognitionConfig());
  });

  StreamSubscription<ActivityEvent> listen({
    void Function(ActivityEvent)? onData,
    void Function(Object)? onError,
    void Function()? onDone,
    Stream<ActivityEvent>? stream,
  }) {
    final subscription = (stream ?? recognition.activityStream).listen(
      onData,
      onError: onError ?? (Object _) {},
      onDone: onDone,
    );
    addTearDown(subscription.cancel);
    return subscription;
  }

  group('activityStream', () {
    test('the first listener starts native updates, later ones share them', () {
      listen();
      listen();

      expect(fake.listenIntervals, [const Duration(seconds: 10)]);
    });

    test('every listener gets every event, at every confidence', () async {
      final first = <ActivityEvent>[];
      final second = <ActivityEvent>[];
      listen(onData: first.add);
      listen(onData: second.add);

      final sent = [
        for (final confidence in ActivityConfidence.values)
          event(ActivityType.walking, confidence, confidence.index),
      ];
      sent.forEach(fake.native!.add);
      await pumpEventQueue();

      expect(first, sent);
      expect(second, sent);
      expect(recognition.lastActivity, sent.last);
    });

    test('the last cancel stops native updates; the next listen restarts '
        'them', () async {
      final first = listen();
      final second = listen();

      await first.cancel();
      expect(fake.nativeStops, 0);
      await second.cancel();
      expect(fake.nativeStops, 1);

      listen();
      expect(fake.listenIntervals, hasLength(2));
    });

    test('an error reaches every listener, closes the stream and stops '
        'native updates', () async {
      final errors = <Object>[];
      var done = 0;
      listen(onError: errors.add, onDone: () => done++);
      listen(onError: errors.add, onDone: () => done++);

      const error = ActivityRecognitionException(
        ActivityErrorCode.permissionDenied,
      );
      fake.native!.addError(error);
      await pumpEventQueue();

      expect(errors, [error, error]);
      expect(done, 2);
      expect(fake.nativeStops, 1);
    });

    test('after an error the old stream stays closed and reading '
        'activityStream again restarts', () async {
      final old = recognition.activityStream;
      listen(stream: old);
      fake.native!.addError(
        const ActivityRecognitionException(ActivityErrorCode.requestFailed),
      );
      await pumpEventQueue();

      var oldDone = false;
      listen(stream: old, onDone: () => oldDone = true);
      await pumpEventQueue();
      expect(oldDone, isTrue);
      expect(fake.listenIntervals, hasLength(1));

      final fresh = recognition.activityStream;
      expect(fresh, isNot(old));
      listen(stream: fresh);
      expect(fake.listenIntervals, hasLength(2));
    });

    test('the stream closes when native updates end', () async {
      var done = false;
      listen(onDone: () => done = true);

      unawaited(fake.native!.close());
      await pumpEventQueue();

      expect(done, isTrue);
    });

    test('is the same stream while open, so StreamBuilder keeps its '
        'subscription', () {
      expect(recognition.activityStream, recognition.activityStream);
    });
  });

  group('configure', () {
    test('rejects a negative interval', () async {
      await expectLater(
        recognition.configure(
          const ActivityRecognitionConfig(interval: Duration(seconds: -1)),
        ),
        throwsArgumentError,
      );
    });

    test(
      'while nobody listens, the next listen uses the new interval',
      () async {
        await recognition.configure(
          const ActivityRecognitionConfig(interval: Duration(seconds: 30)),
        );
        expect(fake.setIntervals, isEmpty);

        listen();
        expect(fake.listenIntervals, [const Duration(seconds: 30)]);
      },
    );

    test('while listening, a changed interval is sent once', () async {
      listen();
      const config = ActivityRecognitionConfig(interval: Duration(seconds: 30));

      await recognition.configure(config);
      await recognition.configure(config);

      expect(fake.setIntervals, [const Duration(seconds: 30)]);
    });

    test('when sending fails, the previous config stays and a retry sends '
        'again', () async {
      listen();
      const error = ActivityRecognitionException(
        ActivityErrorCode.requestFailed,
      );
      fake.setIntervalError = error;
      const config = ActivityRecognitionConfig(interval: Duration(seconds: 30));

      await expectLater(recognition.configure(config), throwsA(error));
      fake.setIntervalError = null;
      await recognition.configure(config);

      expect(fake.setIntervals, [
        const Duration(seconds: 30),
        const Duration(seconds: 30),
      ]);
    });
  });

  group('requestPermission', () {
    test('calls made while one is in progress share it', () async {
      final first = recognition.requestPermission();
      final second = recognition.requestPermission();
      expect(fake.requestCount, 1);

      fake.requestResult.complete(ActivityPermission.granted);

      expect(await first, ActivityPermission.granted);
      expect(await second, ActivityPermission.granted);
    });

    test('a call after the previous one finished asks again', () async {
      fake.requestResult.complete(ActivityPermission.denied);
      await recognition.requestPermission();

      fake.requestResult = Completer()
        ..complete(ActivityPermission.permanentlyDenied);
      expect(
        await recognition.requestPermission(),
        ActivityPermission.permanentlyDenied,
      );
      expect(fake.requestCount, 2);
    });

    test('a failed request does not block the next one', () async {
      const error = ActivityRecognitionException(ActivityErrorCode.noActivity);
      fake.requestResult.completeError(error);
      await expectLater(recognition.requestPermission(), throwsA(error));

      fake.requestResult = Completer()..complete(ActivityPermission.granted);
      expect(await recognition.requestPermission(), ActivityPermission.granted);
      expect(fake.requestCount, 2);
    });
  });

  test('isAvailable, checkPermission and openAppSettings return what the '
      'platform reports', () async {
    fake
      ..available = false
      ..permission = ActivityPermission.permanentlyDenied
      ..settingsOpened = false;

    expect(await recognition.isAvailable(), isFalse);
    expect(
      await recognition.checkPermission(),
      ActivityPermission.permanentlyDenied,
    );
    expect(await recognition.openAppSettings(), isFalse);
  });

  for (final platform in [
    TargetPlatform.fuchsia,
    TargetPlatform.linux,
    TargetPlatform.macOS,
    TargetPlatform.windows,
  ]) {
    group('on ${platform.name}', () {
      setUp(() => debugDefaultTargetPlatformOverride = platform);
      tearDown(() => debugDefaultTargetPlatformOverride = null);

      test('methods answer without reaching the platform', () async {
        expect(await recognition.isAvailable(), isFalse);
        expect(await recognition.checkPermission(), ActivityPermission.denied);
        expect(
          await recognition.requestPermission(),
          ActivityPermission.denied,
        );
        expect(await recognition.openAppSettings(), isFalse);
        expect(fake.calls, 0);
      });

      test('activityStream fails with notAvailable', () async {
        await expectLater(
          recognition.activityStream,
          emitsInOrder([
            emitsError(
              isA<ActivityRecognitionException>().having(
                (e) => e.code,
                'code',
                ActivityErrorCode.notAvailable,
              ),
            ),
            emitsDone,
          ]),
        );
        expect(fake.listenIntervals, isEmpty);
      });
    });
  }
}
