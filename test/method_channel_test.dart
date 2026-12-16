import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_activity/motion_activity.dart';
import 'package:motion_activity/src/method_channel.dart';

Matcher isActivityError(ActivityErrorCode code, [Object? message]) {
  var matcher = isA<ActivityRecognitionException>().having(
    (e) => e.code,
    'code',
    code,
  );
  if (message != null) {
    matcher = matcher.having((e) => e.message, 'message', message);
  }
  return matcher;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final platform = MethodChannelActivityRecognition();
  final calls = <MethodCall>[];

  void answer(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
      calls.add(call);
      return handler(call);
    });
  }

  Object? listenArguments;
  void emit(void Function(MockStreamHandlerEventSink sink) onListen) {
    messenger.setMockStreamHandler(
      platform.eventChannel,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          listenArguments = arguments;
          onListen(sink);
        },
      ),
    );
  }

  tearDown(() {
    calls.clear();
    listenArguments = null;
    messenger.setMockMethodCallHandler(platform.methodChannel, null);
    messenger.setMockStreamHandler(platform.eventChannel, null);
  });

  group('methods', () {
    test(
      'isAvailable returns the platform answer, and false for null',
      () async {
        answer((_) => true);
        expect(await platform.isAvailable(), isTrue);
        answer((_) => null);
        expect(await platform.isAvailable(), isFalse);
        expect(calls.map((c) => c.method), ['isAvailable', 'isAvailable']);
      },
    );

    test('permission names map to ActivityPermission', () async {
      for (final permission in ActivityPermission.values) {
        answer((_) => permission.name);
        expect(await platform.checkPermission(), permission);
        expect(await platform.requestPermission(), permission);
      }
    });

    test('an unknown or missing permission means denied', () async {
      for (final value in ['restricted', null]) {
        answer((_) => value);
        expect(await platform.checkPermission(), ActivityPermission.denied);
        expect(await platform.requestPermission(), ActivityPermission.denied);
      }
    });

    test('openAppSettings returns the platform answer, and false for '
        'null', () async {
      answer((_) => true);
      expect(await platform.openAppSettings(), isTrue);
      answer((_) => null);
      expect(await platform.openAppSettings(), isFalse);
    });

    test('setInterval sends the interval in milliseconds', () async {
      answer((_) => null);
      await platform.setInterval(const Duration(milliseconds: 1500));

      expect(calls.single.method, 'setInterval');
      expect(calls.single.arguments, {'intervalMs': 1500});
    });

    test('a platform error with a known code keeps its code and '
        'message', () async {
      answer((_) => throw PlatformException(code: 'noActivity', message: 'm'));

      await expectLater(
        platform.requestPermission(),
        throwsA(isActivityError(ActivityErrorCode.noActivity, 'm')),
      );
    });

    test('an unknown platform error code becomes requestFailed', () async {
      answer((_) => throw PlatformException(code: 'somethingNew'));

      await expectLater(
        platform.checkPermission(),
        throwsA(isActivityError(ActivityErrorCode.requestFailed)),
      );
    });

    test('a plugin missing from the engine becomes notAvailable', () async {
      for (final call in <Future<Object?> Function()>[
        platform.isAvailable,
        platform.checkPermission,
        platform.requestPermission,
        platform.openAppSettings,
        () => platform.setInterval(Duration.zero),
      ]) {
        await expectLater(
          call(),
          throwsA(isActivityError(ActivityErrorCode.notAvailable)),
        );
      }
    });
  });

  group('activityStream', () {
    Map<String, Object> raw(Object type, {Object timestamp = 0}) => {
      'type': type,
      'confidence': 'high',
      'timestamp': timestamp,
    };

    test('listens with the interval in milliseconds', () async {
      emit((sink) => sink.endOfStream());

      await platform.activityStream(const Duration(seconds: 10)).drain<void>();

      expect(listenArguments, {'intervalMs': 10000});
    });

    test('reads every activity type', () async {
      emit((sink) {
        for (final type in ActivityType.values) {
          sink.success(raw(type.name));
        }
        sink.endOfStream();
      });

      final events = await platform.activityStream(Duration.zero).toList();

      expect(events.map((e) => e.type), ActivityType.values);
    });

    test('reads the confidence and a UTC timestamp', () async {
      emit((sink) {
        sink.success({
          'type': 'walking',
          'confidence': 'medium',
          'timestamp': 1700000000123,
        });
        sink.endOfStream();
      });

      final event = await platform.activityStream(Duration.zero).single;

      expect(
        event,
        ActivityEvent(
          type: ActivityType.walking,
          confidence: ActivityConfidence.medium,
          timestamp: DateTime.fromMillisecondsSinceEpoch(
            1700000000123,
            isUtc: true,
          ),
        ),
      );
      expect(event.timestamp.isUtc, isTrue);
    });

    test(
      'an unknown type or confidence falls back to unknown and low',
      () async {
        emit((sink) {
          sink.success({
            'type': 'teleporting',
            'confidence': 'certain',
            'timestamp': 0,
          });
          sink.endOfStream();
        });

        final event = await platform.activityStream(Duration.zero).single;

        expect(event.type, ActivityType.unknown);
        expect(event.confidence, ActivityConfidence.low);
      },
    );

    test('accepts a timestamp sent as a double', () async {
      emit((sink) {
        sink.success(raw('still', timestamp: 1.5e12));
        sink.endOfStream();
      });

      final event = await platform.activityStream(Duration.zero).single;

      expect(event.timestamp.millisecondsSinceEpoch, 1500000000000);
    });

    for (final unreadable in <Object?>[
      {'type': 'walking', 'confidence': 'high'},
      {'type': 'walking', 'confidence': 'high', 'timestamp': '0'},
      'walking',
    ]) {
      test('an unreadable event ($unreadable) becomes requestFailed', () async {
        emit((sink) => sink.success(unreadable));

        await expectLater(
          platform.activityStream(Duration.zero),
          emitsError(
            isActivityError(
              ActivityErrorCode.requestFailed,
              contains('Unreadable activity event from the platform'),
            ),
          ),
        );
      });
    }

    test('a native error keeps its code and message', () async {
      emit((sink) => sink.error(code: 'permissionDenied', message: 'm'));

      await expectLater(
        platform.activityStream(Duration.zero),
        emitsError(isActivityError(ActivityErrorCode.permissionDenied, 'm')),
      );
    });

    test('an unknown native error code becomes requestFailed', () async {
      emit((sink) => sink.error(code: 'somethingNew'));

      await expectLater(
        platform.activityStream(Duration.zero),
        emitsError(isActivityError(ActivityErrorCode.requestFailed)),
      );
    });
  });
}
