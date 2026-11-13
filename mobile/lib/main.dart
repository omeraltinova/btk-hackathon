import 'package:flutter/material.dart';

import 'app.dart';
import 'core/api/api_client.dart';
import 'core/storage/token_store.dart';
import 'services/api_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await TokenStore.create();
  final api = ApiService(ApiClient(), ApiClient());
  final refreshBus = RefreshBus();
  final state = AppState(api: api, store: store, refreshBus: refreshBus);
  runApp(CuzdanKocuApp(state: state, refreshBus: refreshBus));
}
