# Cüzdan Koçu mobil

Flutter istemcisi `frontend/` web uygulamasıyla aynı FastAPI backend'ini kullanır.
Kurulum, backend hazırlığı ve demo verisi için kökteki [SETUP.md](../SETUP.md)
dosyasına bakın. Mobil uygulamayı çalıştırmak için:

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_URL=http://<sunucu-adresi>:8000
flutter analyze
flutter test
flutter build apk --debug
```

Android emülatörde varsayılan adres `10.0.2.2:8000`, iOS simülatörde
`localhost:8000` adresidir. Gerçek cihazda telefonun erişebildiği bir adres
belirtilmelidir. iOS cihazda aynı ağdaki geliştirme sunucusuna erişirken
istenen yerel ağ iznini verin. Üretimde HTTPS kullanın.

Mobil parite çalışması sürüyor. Sesli koç Gemini Live ve kaskad kayıt, STT,
sohbet ve TTS akışlarını destekler. Live oturumu, ekranlar ve cihaz izinleri
gerçek backend ve fiziksel cihazlarla henüz doğrulanmadı.

Gerçek backend sözleşme testi yalnızca ayrı, disposable ve demo verisi yüklenmiş
bir veritabanıyla çalıştırılmalıdır. Test geçici kayıtlar ve sohbet oluşturur:

```bash
flutter test --dart-define=API_URL=http://127.0.0.1:18000 \
  --dart-define=RUN_BACKEND_INTEGRATION=true test/backend_contract_test.dart
```

Fişin multipart yükleme ve onay sözleşmesi, gerçek OCR veya MinIO gerektirmeyen
bir test sunucusuyla ayrıca doğrulanabilir. Yalnızca demo verisi yüklenmiş ayrı
bir test veritabanı kullanın; aşağıdaki ilk komutu depo kökünden çalıştırın:

```bash
DATABASE_URL=postgresql+psycopg://<kullanıcı>@127.0.0.1:<port>/<test_veritabanı> \
  backend/.venv/bin/python mobile/test/support/receipt_api.py
```

Sunucu çalışırken başka bir terminalde `mobile/` dizininden:

```bash
flutter test --dart-define=API_URL=http://127.0.0.1:18000 \
  --dart-define=RUN_RECEIPT_INTEGRATION=true test/backend_contract_test.dart
```

Bu test OCR ve dosya saklamayı taklit eder; sağlayıcı veya cihaz kamerasını
doğrulamaz. Test bitince sunucuyu durdurun.

Android emülatörde giriş, işlem kaydı ve aile profili kapsamını gerçek backend
ile denetlemek için aşağıdaki test isteğe bağlıdır. Yalnızca ayrı bir demo
veritabanı ve test emülatörü kullanın: test uygulamanın güvenli oturumunu
sıfırlar, geçici bir işlem oluşturup siler ve çıkış yapar. Backend'in host
üzerinde `127.0.0.1:18000` adresinde çalıştığından emin olun.

```bash
flutter test integration_test/demo_smoke_test.dart -d emulator-5554 \
  --dart-define=API_URL=http://10.0.2.2:18000 \
  --dart-define=RUN_DEVICE_SMOKE=true
```
