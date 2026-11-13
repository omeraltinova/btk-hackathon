/// A failed API call. [statusCode] is 0 for transport failures (no response).
/// [message] is always Turkish and safe to show to the user.
class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  bool get isNetworkError => statusCode == 0;
  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Maps a backend error into a Turkish, user-facing message. The backend already
/// returns Turkish `detail` strings for known errors; this covers the rest. The
/// rules mirror `frontend/lib/api.ts` so web and mobile speak the same way.
String describeApiError(int statusCode, String? detail) {
  final trimmed = detail?.trim();
  if (trimmed != null && trimmed.isNotEmpty) return trimmed;
  if (statusCode == 0) return 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.';
  if (statusCode == 401) return 'Oturum süresi dolmuş olabilir, tekrar giriş yap.';
  if (statusCode == 403) return 'Bu işlem için yetkin yok.';
  if (statusCode == 404) return 'Aradığın şey bulunamadı.';
  if (statusCode >= 500) return 'Sunucuda bir sorun çıktı, biraz sonra tekrar dener misin?';
  return 'Bir sorun çıktı, tekrar dener misin?';
}
