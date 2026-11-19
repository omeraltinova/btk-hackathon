# Cüzdan Koçu — Mobil Uygulama (Dart & Flutter)

Cüzdan Koçu'nun **Dart 3 / Flutter 3** ile yazılmış çapraz platform (Android, iOS, macOS, Web) mobil istemcisidir. Mevcut Next.js web arayüzü (`../frontend`) korunarak aynı FastAPI backend (`../backend`) sözleşmesi ve **Household Ledger** tasarım dili mobil ergonomiye uyarlanmıştır.

## Özellik Eşitliği

- **Giriş / Kayıt / Demo Hesaplar:** 4 grupta tek dokunuşla demo girişi, e-posta/şifre kaydı, uygulama içi sunucu adresi ayarı.
- **Panel & Çocuk Lite Modu:** Aylık KPI zarfları, proaktif koç notları, bildirim zili (geri alma destekli), harcama grafiği, ay sonu projeksiyonu, aylık özet paylaşımı, karşılaştırmalı kategori bandı, yetişkin ürün turu ve 18 yaş altı (`age_status == 'minor'`) otomatik çocuk teması + 6 rozet rafı.
- **İşlemler, Tekrarlayanlar & Fiş OCR:** Tek seferlik gelir/gider ekleme/düzenleme/silme, tekrarlayan kayıt yönetimi (`materialize`), kamera/galeri ile fiş yükleme ve düzenle-onayla akışı.
- **Gelir / Gider Analizi:** Dönem seçici, aylık karşılaştırma grafiği, kategori dağılımı ve tekrarlayan ödeme eşleştirme analizi.
- **Hedefler & Zarf Bütçeleri:** Birikim ve harcama azaltma hedefleri, katkı ekleme, durum geçişleri ve aylık kategori zarf bütçeleri.
- **Finans Okulu:** 17 derslik seviye kataloğu, özel ders üretici ve haftalık ISO-hafta quiz kartı.
- **AI Koç Sohbeti & Sesli Koç:** Canlı SSE akışı, grafik/görsel/DOCX rapor kartları, onay fişi (HITL), araç izi, sohbet geçmişi, mikrofon STT, yanıt TTS, Gemini Live realtime WebSocket ve OpenRouter Cascade ses döngüsü.
- **Aile Modu & Hesap / Koç Hafızası:** Ebeveyn aile finans özeti, kişi bazlı grafikler, çocuk profili ekleme/düzenleme/silme ve güvenli profil geçişi; hesap düzenleme, ZIP dışa aktarma, demo silme koruması ve koç hafızası yönetimi.

## Çalıştırma

```bash
flutter pub get
flutter run
```

Varsayılan API adresleri:
- Android emülatör: `http://10.0.2.2:8000`
- iOS Simulator / macOS / Web: `http://localhost:8000`
- Özel adres için: `flutter run --dart-define=API_URL=http://<LAN_IP>:8000`

## Doğrulama

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```
