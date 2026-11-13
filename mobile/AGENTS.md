# mobile/ — Cüzdan Koçu Flutter istemcisi

Bu klasör, web (`frontend/`) ile **aynı FastAPI backend'ini** kullanan Flutter
mobil uygulamasını içerir. Kapsam ve mimari kararlar için `docs/master_plan.md`
§12.4 (v0.40) esas alınır.

## Kurallar

- Tüm UI metinleri **Türkçe**; para her zaman `lib/core/format.dart` içindeki
  kuruş tabanlı yardımcılarla formatlanır (`1.250,50 ₺`) — money için asla
  `double` kullanılmaz (İK-2 mobil karşılığı).
- Tarihler `gg.aa.yyyy`, saat `HH:mm`; para/tarih formatı değişirse testler
  (`test/format_test.dart`) güncellenmelidir.
- JWT `flutter_secure_storage`'da tutulur; aile profil değiştirme
  (parent → child) `POST /api/family/switch/{id}` token'ı ile `SessionController`
  üzerinden yönetilir. Aile ve hesap uç noktaları her zaman ebeveyn token'ını
  kullanır (`tokenOverride` mekânizması).
- Sesli koç mobilde kaskad modeldedir (kayıt → `/api/stt` → `/api/chat/stream`
  → `/api/tts`); Gemini Live WebSocket bu MVP'de bağlanmaz (§12.4).
- State yönetimi Riverpod (codegen yok); yeni ekranlar `lib/features/` altına
  `ConsumerStatefulWidget` olarak eklenir.
- Backend adresi `--dart-define=API_URL=...` ile verilir; varsayılanlar
  `lib/core/config.dart` içindedir.

## Yapı

```
lib/
├── main.dart, app.dart, app_theme.dart   # kabuk, router, tema (adult + kid)
├── core/        # config, format (kuruş), money_input, sse
├── data/        # models, api_client, services, session, local_state
├── shared/      # ledger kart, eyebrow, stat tile, toast vb.
└── features/    # auth, dashboard, transactions, receipts, income_expense,
                 # goals, chat, learn, family, account, notifications
```

## Doğrulama

```bash
make mobile-lint     # flutter analyze (0 error hedefi)
make mobile-test     # flutter test
flutter build ios --debug --no-codesign   # uçtan uca derleme kanıtı
```
