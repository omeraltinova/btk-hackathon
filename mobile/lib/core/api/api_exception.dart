/// User-facing API failure. `status == 0` means transport failure.
class ApiException implements Exception {
  ApiException(this.status, this.message);

  final int status;
  final String message;

  bool get isUnauthorized => status == 401;
  bool get isForbidden => status == 403;

  @override
  String toString() => message;
}

/// Maps backend/transport failures to Turkish copy, mirroring the web client.
String describeApiError(int status, String? detail) {
  final trimmed = detail?.trim() ?? '';
  if (trimmed.isNotEmpty) return trimmed;
  if (status == 0) {
    return 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.';
  }
  if (status == 401) return 'Oturum süresi dolmuş olabilir, tekrar giriş yap.';
  if (status == 403) return 'Bu işlem için yetkin yok.';
  if (status == 404) return 'Aradığın şey bulunamadı.';
  if (status >= 500) {
    return 'Sunucuda bir sorun çıktı, biraz sonra tekrar dener misin?';
  }
  return 'Bir sorun çıktı, tekrar dener misin?';
}
