// Entrypoint for Cüzdan Koçu native Flutter mobile application.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final appState = AppState(prefs: prefs);
  runApp(CuzdanKocuApp(state: appState));
}
