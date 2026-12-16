/// The platform side of motion_activity, for fakes in tests.
///
/// Apps only need `package:motion_activity/motion_activity.dart`. Import this
/// library to replace [ActivityRecognitionPlatform.instance], for example
/// with a fake that emits chosen events in widget tests.
library;

export 'src/exception.dart';
export 'src/models.dart';
export 'src/platform_interface.dart';
