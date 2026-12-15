
import 'motion_activity_platform_interface.dart';

class MotionActivity {
  Future<String?> getPlatformVersion() {
    return MotionActivityPlatform.instance.getPlatformVersion();
  }
}
