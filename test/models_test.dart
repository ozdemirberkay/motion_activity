import 'package:flutter_test/flutter_test.dart';
import 'package:motion_activity/motion_activity.dart';

void main() {
  group('ActivityConfidence', () {
    const low = ActivityConfidence.low;
    const medium = ActivityConfidence.medium;
    const high = ActivityConfidence.high;

    test('compares from least to most sure', () {
      expect(low < medium, isTrue);
      expect(medium <= medium, isTrue);
      expect(high > medium, isTrue);
      expect(medium >= low, isTrue);
      expect(low >= medium, isFalse);
      expect(high < high, isFalse);
    });

    test('every operator agrees with the declaration order', () {
      for (final a in ActivityConfidence.values) {
        for (final b in ActivityConfidence.values) {
          expect(a < b, a.index < b.index, reason: '$a < $b');
          expect(a <= b, a.index <= b.index, reason: '$a <= $b');
          expect(a > b, a.index > b.index, reason: '$a > $b');
          expect(a >= b, a.index >= b.index, reason: '$a >= $b');
        }
      }
    });
  });

  group('ActivityEvent', () {
    final walking = ActivityEvent(
      type: ActivityType.walking,
      confidence: ActivityConfidence.high,
      timestamp: DateTime.utc(2026),
    );

    test('is equal to an event with the same fields', () {
      final same = ActivityEvent(
        type: ActivityType.walking,
        confidence: ActivityConfidence.high,
        timestamp: DateTime.utc(2026),
      );

      expect(same, walking);
      expect(same.hashCode, walking.hashCode);
    });

    test('differs when any field differs', () {
      final others = [
        ActivityEvent(
          type: ActivityType.running,
          confidence: ActivityConfidence.high,
          timestamp: DateTime.utc(2026),
        ),
        ActivityEvent(
          type: ActivityType.walking,
          confidence: ActivityConfidence.low,
          timestamp: DateTime.utc(2026),
        ),
        ActivityEvent(
          type: ActivityType.walking,
          confidence: ActivityConfidence.high,
          timestamp: DateTime.utc(2026, 1, 1, 0, 0, 1),
        ),
      ];

      for (final other in others) {
        expect(other, isNot(walking));
      }
    });

    test('toString names every field', () {
      expect(
        walking.toString(),
        'ActivityEvent(type: walking, confidence: high, '
        'timestamp: 2026-01-01T00:00:00.000Z)',
      );
    });
  });

  group('ActivityRecognitionConfig', () {
    test('defaults to a 10 second interval', () {
      expect(
        const ActivityRecognitionConfig().interval,
        const Duration(seconds: 10),
      );
    });

    test('is equal when the interval is equal', () {
      const config = ActivityRecognitionConfig(interval: Duration(seconds: 5));

      expect(
        config,
        const ActivityRecognitionConfig(interval: Duration(seconds: 5)),
      );
      expect(
        config.hashCode,
        const ActivityRecognitionConfig(interval: Duration(seconds: 5))
            .hashCode,
      );
      expect(config, isNot(const ActivityRecognitionConfig()));
    });

    test('toString shows the interval', () {
      expect(
        const ActivityRecognitionConfig().toString(),
        'ActivityRecognitionConfig(interval: 0:00:10.000000)',
      );
    });
  });

  group('ActivityRecognitionException', () {
    test('toString shows the code, and the message when there is one', () {
      expect(
        const ActivityRecognitionException(ActivityErrorCode.notAvailable)
            .toString(),
        'ActivityRecognitionException(notAvailable)',
      );
      expect(
        const ActivityRecognitionException(
          ActivityErrorCode.requestFailed,
          'timeout',
        ).toString(),
        'ActivityRecognitionException(requestFailed: timeout)',
      );
    });
  });
}
