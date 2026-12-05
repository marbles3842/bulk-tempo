import 'dart:async';

import 'package:bulk_tempo/core/constants/locale_constants.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bulk_tempo/app/app.dart';

import 'package:intl/date_symbol_data_local.dart';

import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // App Check is only configured for Android and Apple. A failed activation
  // must not block runApp; Gemini calls will be rejected instead.
  if (!kIsWeb) {
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider: kDebugMode
            ? AndroidProvider.debug
            : AndroidProvider.playIntegrity,
        appleProvider: kDebugMode
            ? AppleProvider.debug
            : AppleProvider.appAttest,
      );
    } catch (error, stackTrace) {
      debugPrint('FirebaseAppCheck activation failed: $error\n$stackTrace');
    }
  }

  await initializeDateFormatting(LocaleConstants.english, null);
  await initializeDateFormatting(LocaleConstants.polish, null);

  runApp(const ProviderScope(child: BulkTempoApp()));
}
