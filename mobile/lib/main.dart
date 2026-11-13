import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuzdan_kocu/app/app.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      // API failures show their Turkish message at once; no background retries.
      retry: (_, _) => null,
      child: const CuzdanKocuApp(),
    ),
  );
}
