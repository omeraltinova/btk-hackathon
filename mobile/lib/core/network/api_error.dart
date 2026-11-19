/// Typed API exception carrying HTTP status and Turkish user-facing detail.
class ApiError implements Exception {
  const ApiError(this.status, this.detail);

  final int status;
  final String detail;

  static String describe(int status, String? rawDetail) {
    if (rawDetail != null && rawDetail.trim().isNotEmpty) {
      return rawDetail.trim();
    }
    if (status == 0) {
      return 'Sunucuya ulaşılamadı, internet bağlantını kontrol et.';
    }
    if (status == 401) {
      return 'Oturum süresi dolmuş olabilir, tekrar giriş yap.';
    }
    if (status == 403) {
      return 'Bu işlem için yetkin yok.';
    }
    if (status == 404) {
      return 'Aradığın şey bulunamadı.';
    }
    if (status >= 500) {
      return 'Sunucuda bir sorun çıktı, biraz sonra tekrar dener misin?';
    }
    return 'Bir sorun çıktı, tekrar dener misin?';
  }

  @override
  String toString() => detail;
}
