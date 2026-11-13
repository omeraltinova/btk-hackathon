import 'dart:typed_data';

import 'package:cuzdan_kocu/core/api/api_client.dart';

/// Full data export (`/api/exports/all.zip`): transactions, subscriptions and goals in one ZIP.
class AccountExportRepository {
  const AccountExportRepository(this._api);

  final ApiClient _api;

  Future<Uint8List> downloadAllZip() => _api.getBytes('/api/exports/all.zip');
}
