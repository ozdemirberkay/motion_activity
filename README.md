# motion_activity

Streams the user's current activity (in vehicle, cycling, running, walking, still) with a confidence level and a timestamp, on Android and iOS.
Permission handling is built in, so no extra permission package is needed.

It uses Activity Recognition from Google Play services on Android and Core Motion on iOS.

## Installation

```yaml
dependencies:
  motion_activity: ^0.1.0
```

### Android

Nothing to add. The plugin declares the `ACTIVITY_RECOGNITION` permission and its receiver in its own manifest.
Requires Android 7.0 (API 24) or later and Google Play services.

### iOS

Add a usage description to `ios/Runner/Info.plist`:

```xml
<key>NSMotionUsageDescription</key>
<string>This app uses your activity to ...</string>
```

Requires iOS 15 or later. Both Swift Package Manager and CocoaPods work.

## Usage

```dart
import 'package:motion_activity/motion_activity.dart';

final recognition = ActivityRecognition.instance;

if (!await recognition.isAvailable()) return;

var permission = await recognition.checkPermission();
if (permission == ActivityPermission.denied) {
  permission = await recognition.requestPermission();
}
if (permission != ActivityPermission.granted) return;

await recognition.configure(const ActivityRecognitionConfig(
  interval: Duration(seconds: 10),
  minConfidence: ActivityConfidence.medium,
));

final subscription = recognition.activityStream.listen(
  (event) => print('${event.type} ${event.confidence} ${event.timestamp}'),
  onError: (Object error) {
    if (error is ActivityRecognitionException) print(error.code);
  },
);

// Later:
await subscription.cancel();
```

- `activityStream` is a broadcast stream. The first listener starts native updates and the last one to cancel stops them.
- Every error closes the stream. After fixing the cause, for example by getting the permission, listen again.
- `configure` applies to all listeners. Events below `minConfidence` are dropped.
- `lastActivity` holds the last event that passed the filter in this process.
- The same activity can be reported again and again. Use `.distinct()` if you only want changes.

## Permissions

| Value | Meaning |
| --- | --- |
| `granted` | Activity updates can be started. |
| `denied` | Not granted yet; `requestPermission` can show the system dialog. |
| `permanentlyDenied` | Only the user can enable it, in system settings. Use `openAppSettings`. |

- On Android 9 and lower the permission is granted at install time, so the result is always `granted`.
- On Android 11 and later, dismissing the dialog by tapping outside may be reported as `permanentlyDenied`. The next `requestPermission` call shows the dialog again.
- On iOS, one denial makes the permission `permanentlyDenied`.
- On Android, revoking the permission in settings ends the app process. The next listen fails with `permissionDenied`.

## Platform differences

| | Android | iOS |
| --- | --- | --- |
| Interval | `interval` is a hint to Play services | Ignored; Core Motion reports when the activity changes |
| Timestamp | When the activity was detected | When the activity started |
| Several activities at once | The most likely one is reported | The first true flag wins, in this order: in vehicle, cycling, running, walking, still |
| While still | Updates pause after the device stays still for a while and resume on movement | No pause |
| In the background | Events arrive as long as the process is alive | Events stop while the app is suspended; missed ones are not delivered |
| Several Flutter engines | All of them receive events; they share one interval and the last one set applies | Each engine listens independently |

The plugin does not keep the process alive. To get events in the background, the app needs something that keeps it running, such as its own location tracking.

## Error codes

All errors are `ActivityRecognitionException`. Methods throw it and `activityStream` emits it as an error.

| Code | When | Where |
| --- | --- | --- |
| `notAvailable` | The device or platform does not support activity recognition, or Google Play services is missing or outdated | Stream |
| `permissionDenied` | Listening started without the permission | Stream |
| `usageDescriptionMissing` | `NSMotionUsageDescription` is missing from the iOS `Info.plist` | `requestPermission`, stream |
| `noActivity` | Android has no foreground activity to show the permission dialog | `requestPermission` |
| `requestFailed` | The Play services or Core Motion request failed | Stream |

On platforms other than Android and iOS, including the web, `isAvailable` returns `false`, `checkPermission` and `requestPermission` return `denied`, `openAppSettings` returns `false`, and `activityStream` fails with `notAvailable`.

## Limitations

- No events are delivered while the app is closed.
- Emulators and the iOS simulator do not produce activities. Test on a real device.

## License

MIT. See [LICENSE](LICENSE).
