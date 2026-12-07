// utilities/device_env.dart
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';

class DeviceEnv {
  static bool isPhysicalDevice = false;

  static Future<void> init() async {
    final info = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      isPhysicalDevice = (await info.androidInfo).isPhysicalDevice;
    } else if (Platform.isIOS) {
      isPhysicalDevice = (await info.iosInfo).isPhysicalDevice;
    }
  }
}