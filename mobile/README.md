# Cüzdan Koçu — Flutter mobil uygulaması

Türk aileleri için proaktif finans koçunun Dart/Flutter istemcisi. Aynı FastAPI
backend'ine bağlanır; web uygulaması (`../frontend`) korunmuştur.

Ayrıntılı mimari, özellik eşitliği matrisi ve adaptasyon notları:
[`../docs/mobile.md`](../docs/mobile.md).

## Hızlı başlangıç

```bash
# 1) Backend (repo kökünde)
make dev
docker compose exec -T backend uv run alembic upgrade head
docker compose exec -T backend uv run python -m app.workers.demo_seed

# 2) Mobil
cd mobile
flutter pub get
flutter run                 # iOS simülatörü / bağlı cihaz
```

Varsayılan API adresleri:

- iOS simülatörü: `http://localhost:8000`
- Android emülatörü: `http://10.0.2.2:8000`
- Fiziksel cihaz: giriş ekranındaki **Sunucu adresi** ile ayarla veya
  `flutter run --dart-define=API_BASE_URL=http://<ip>:8000`

Demo hesaplar giriş ekranında listelenir; tek dokunuşla giriş yapılır
(`ayse@demo.cuzdan-kocu.app` / `demo123`).

## Kontroller

```bash
flutter analyze
flutter test
flutter build ios --simulator --no-codesign
```

## Yapı

- `lib/core/` — API istemcisi, Türkçe para/tarih biçimi, tema, depolama.
- `lib/models/` — backend sözleşmesinin Dart modelleri.
- `lib/services/` — endpoint facade'ı, TTS oynatıcı, ses kaydedici.
- `lib/state/` — oturum, aktif çocuk profili, tema, ekranlar arası handoff.
- `lib/screens/` — auth, panel, işlemler, gelir/gider, hedefler/zarflar,
  Finans Okulu, sohbet/geçmiş, aile, hesap/hafıza.
- `lib/widgets/` — defter/fiş/zarf tasarım sistemi, grafikler, formlar.

## Notlar

- Para `int` kuruş olarak işlenir; `1.250,50 ₺` biçiminde gösterilir.
- Tarihler Europe/Istanbul, `gg.aa.yyyy`.
- Çocuk lite modu `age_status='minor'` ile otomatik açılır.
- JWT hackathon için `shared_preferences`'ta; üretimde Keychain/Keystore
  kullanılmalı.
- Sesli sohbet mobilde `STT → mevcut ajan → TTS` cascade akışıyla çalışır.
