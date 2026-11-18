# Cüzdan Koçu — Mobil (`mobile/`)

Türk aileleri için proaktif yapay zeka finans koçu **Cüzdan Koçu**'nun Dart ve Flutter ile geliştirilmiş yerel (native) mobil istemcisidir. Mevcut Next.js web arayüzündeki (`frontend/`) tüm özellikleri ve **Ev Defteri** / **Mini Cüzdan (KidLite)** görsel dilini mobil ekranlara uyarlar.

## Hızlı Başlangıç

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

- **iOS Simülatör / macOS:** Varsayılan olarak `http://localhost:8000` adresindeki FastAPI servisine bağlanır.
- **Android Emülatör:** Varsayılan olarak `http://10.0.2.2:8000` adresini kullanır.
- **Fiziksel Cihaz (Yerel Ağ):** Giriş veya Hesap ekranındaki **Sunucu bağlantısı** penceresinden bilgisayarınızın yerel IP adresini (`http://192.168.x.x:8000`) kaydedebilirsiniz.

Ayrıntılı kurulum için kök dizindeki [`../SETUP.md`](../SETUP.md) ve [`../docs/master_plan.md`](../docs/master_plan.md) belgelerine bakabilirsiniz.
