# motion_activity

[![pub package](https://img.shields.io/pub/v/motion_activity.svg)](https://pub.dev/packages/motion_activity)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Streams the user's current activity (in vehicle, cycling, running, walking, still) with a confidence level and a timestamp, on Android and iOS.
Permission handling is built in, so no extra permission package is needed.

## Requirements

Flutter 3.44 or later (Dart 3.12 or later).

| Platform | Minimum version | Uses |
| --- | --- | --- |
| Android | 7.0 (API 24), with Google Play services | Activity Recognition API |
| iOS | 15.0 | Core Motion |

## Installation

```sh
flutter pub add motion_activity
```

### Android

No setup is needed. The plugin declares the `ACTIVITY_RECOGNITION` permission in its own manifest.

### iOS

Add a usage description to `ios/Runner/Info.plist`:

```xml
<key>NSMotionUsageDescription</key>
<string>This app uses your activity to ...</string>
```

Both Swift Package Manager and CocoaPods are supported.

## Usage

```dart
import 'package:motion_activity/motion_activity.dart';

final recognition = ActivityRecognition.instance;

if (!await recognition.isAvailable()) return;

var permission = await recognition.checkPermission();
if (permission != ActivityPermission.granted) {
  permission = await recognition.requestPermission();
}
// Still permanentlyDenied: explain why and offer openAppSettings().
if (permission != ActivityPermission.granted) return;

await recognition.configure(const ActivityRecognitionConfig(
  interval: Duration(seconds: 10),
));

final subscription = recognition.activityStream
    .where((event) => event.confidence >= ActivityConfidence.medium)
    .listen(
      (event) => print('${event.type} ${event.confidence} ${event.timestamp}'),
      onError: (Object error) {
        if (error is ActivityRecognitionException) print(error.code);
      },
    );

// Later:
await subscription.cancel();
```

- `activityStream` is a broadcast stream. The first listener starts native updates and the last one to cancel stops them.
- Every error closes the stream. After fixing the cause, read `activityStream` again and listen to it.
- The same activity is reported repeatedly with new timestamps. To get only changes, use `.distinct((a, b) => a.type == b.type)`.
- `lastActivity` holds the last event received in this process.

See the [example app](example/lib/main.dart) for a complete screen.

## Permissions

| Value | Meaning |
| --- | --- |
| `granted` | Activity updates can be started. |
| `denied` | Not granted yet; `requestPermission` can show the system dialog. |
| `permanentlyDenied` | Only the user can enable it in system settings. Use `openAppSettings`. |

On iOS, a single denial makes the permission `permanentlyDenied`. On Android 9 and lower, the permission is granted at install time.

## Errors

Errors are reported as `ActivityRecognitionException`: methods throw it and `activityStream` emits it. Its `code` is one of:

- `notAvailable`: the device does not support activity recognition, or Google Play services is missing or outdated.
- `permissionDenied`: listening started without the permission.
- `usageDescriptionMissing`: `NSMotionUsageDescription` is missing from `Info.plist`.
- `noActivity`: Android had no foreground activity to show the permission dialog.
- `requestFailed`: the Play services or Core Motion request failed.

On other platforms, including the web, `isAvailable` returns `false` and `activityStream` fails with `notAvailable`.

## Platform differences

| | Android | iOS |
| --- | --- | --- |
| Interval | A hint to Play services | Ignored; updates arrive when the activity changes |
| Timestamp | When the activity was detected | When the activity started |
| While still | Updates pause and resume on movement | No pause |
| In the background | Events arrive while the process is alive | Events stop while the app is suspended |

## Testing

To fake the platform in tests, extend `ActivityRecognitionPlatform` from `package:motion_activity/motion_activity_platform_interface.dart` and assign it to `ActivityRecognitionPlatform.instance`.

## Limitations

- The plugin does not keep the app running. To receive events in the background, the app must stay alive by other means, such as its own location tracking. No events are delivered while the app is closed.
- Emulators and the iOS simulator do not report activities. Test on a real device.

## License

MIT. See [LICENSE](LICENSE).
