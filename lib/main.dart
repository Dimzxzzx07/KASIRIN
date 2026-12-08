import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'core/constants/app_constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Desktop window management (laptop targets).
  try {
    if (!Platform.isAndroid && !Platform.isIOS) {
      await windowManager.ensureInitialized();
      await windowManager.waitUntilReadyToShow(
        const WindowOptions(
          title: AppConstants.appName,
          size: Size(1280, 820),
          minimumSize: Size(900, 620),
          center: true,
          backgroundColor: Color(0xFFFFFDF7),
        ),
        () async {
          await windowManager.show();
          await windowManager.focus();
        },
      );
    }
  } catch (_) {
    // window_manager unsupported on this platform - ignore.
  }

  runApp(const KasirinApp());
}
