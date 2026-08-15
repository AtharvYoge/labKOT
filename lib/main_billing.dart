import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'billing_app.dart';
import 'services/logging/counter_file_log.dart';

/// LabKOT Counter entry point — start this FIRST (master server + SQLite).
///
/// After the server is running, start waiter/kitchen apps.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      CounterFileLog.error(
        'Flutter error: ${details.exceptionAsString()}',
      );
    };
    WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
      CounterFileLog.error('Uncaught error', error: error);
      return false;
    };
    await CounterFileLog.initialize();
    CounterFileLog.info('LabKOT Counter starting');
  }
  runApp(const CounterApp());
}
