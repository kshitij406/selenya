import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'ui/design/tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _keepRecordsOutOfTheLog();
  registerDesignFontLicences();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ProviderScope(child: SelenyaApp()));
}

/// The text of a database error quotes the record it was about, such as a date,
/// and Flutter would print it to the phone's log. Only its type is safe.
void _keepRecordsOutOfTheLog() {
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Unhandled ${error.runtimeType}\n$stack');
    return true;
  };
  if (kReleaseMode) {
    FlutterError.onError = (details) =>
        debugPrint('Flutter error ${details.exception.runtimeType}');
  }
}
