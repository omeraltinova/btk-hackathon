# Cüzdan Koçu — Mobil Uygulama (Flutter)

Bu doküman, web uygulamasının yanında yaşayan Dart/Flutter mobil istemcisini
anlatır. Web (Next.js) **korunmuştur**; mobil uygulama aynı FastAPI backend'ine
bağlanır ve aynı kapsam kurallarını (İK-4..İK-8) kullanır.

- **Branch:** `mobile-deepseek-v4.1-flash-opencode`
- **Worktree:** `../btk-hackathon-mobile`
- **Kod:** `mobile/`
- **Flutter:** 3.47.5 · **Dart:** 3.13.4
- **Hedef platformlar:** iOS + Android (web istemci ayrı Next.js uygulamasıdır)

---

## 1. Neden ayrı bir Flutter istemcisi?

Web uygulaması jüri ve masaüstü demo için kanonik yüzey olarak kalır. Mobil
uygulama aynı ürünü telefon bağlamında sunar:

- Alt navigasyon + çekmece ile tek elle kullanım,
- dokunma hedefleri ve daha büyük tipografi,
- kamera/galeri ile fiş çekme,
- mikrofon ve sağlayıcı destekli sesli koç,
- çocuk lite modu için ayrı, daha sıcak palet,
- OS paylaşım sayfası üzerinden ZIP/DOCX dışa aktarma.

Yeni endpoint, tablo veya migration **eklenmedi**. Mobil istemci mevcut
`/api/*` sözleşmesini tüketir.

---

## 2. Mimari

```
mobile/lib/
├── main.dart                     # TokenStore + ApiService + AppState bootstrap
├── app.dart                      # MaterialApp, tema seçimi, AppGate
├── core/
│   ├── api/
│   │   ├── api_client.dart       # JSON, multipart, binary, SSE
│   │   └── api_exception.dart    # Türkçe hata eşleme
│   ├── format/tl_format.dart     # ₺ / gg.aa.yyyy / Europe-Istanbul
│   ├── storage/token_store.dart  # oturum, aktif profil, UI tercihleri
│   └── theme/
│       ├── app_palette.dart      # light/dark/kid palettes (ThemeExtension)
│       └── app_theme.dart        # Afacad + Commissioner, Material 3
├── models/                       # API sözleşmesinin Dart karşılıkları
├── services/
│   ├── api_service.dart          # tüm endpoint'lerin tipli facade'ı
│   ├── tts_player.dart           # /api/tts → WAV → just_audio
│   └── voice_recorder.dart       # mikrofon → /api/stt
├── state/app_state.dart          # oturum, aktif çocuk profili, tema, handoff
├── screens/
│   ├── auth/                     # giriş + demo seçici + kayıt
│   ├── shell/                    # alt navigasyon, çekmece, ShellController
│   ├── dashboard/                # panel + onboarding + paylaşım
│   ├── transactions/             # tek işlem, tekrarlayan, fiş
│   ├── income_expense/           # tarih aralığı, dağılım, tekrar analizi
│   ├── goals/                    # hedefler + zarflar
│   ├── learn/                    # Finans Okulu + haftalık quiz
│   ├── chat/                     # SSE sohbet + geçmiş
│   ├── family/                   # ebeveyn özeti + profil yönetimi
│   └── account/                  # hesap, hafıza, export, silme
└── widgets/                      # ledger/receipt/envelope tasarım sistemi
```

### Durum yönetimi

- `provider` + `ChangeNotifier`.
- `AppState`: oturum tokenı, aktif çocuk profili, tema, başlanan dersler,
  haftalık e-posta tercihi, ekranlar arası sohbet handoff'u.
- `RefreshBus`: mutasyon sonrası ekranların veriyi yenilemesi.
- `ShellController`: sekme değiştirme ve "fiş tara / zarflar / hedef detayı"
  gibi hedefli açılışlar.

### API istemcisi

`ApiClient` iki modda kullanılır:

1. `api`: etkin profil tokenı (ebeveyn → çocuk geçişinde çocuk tokenı).
2. `parentApi`: hesap ve aile yönetimi için her zaman ebeveyn tokenı
   (web'deki `useActiveProfile:false` karşılığı).

SSE için `POST /api/chat/stream` `data:` blokları satır satır çözülür;
`message_start`, `tool_call`, `tool_result`, `image`, `approval_required`,
`delta`, `done` olayları web ile aynı şekilde işlenir.

---

## 3. Tasarım adaptasyonu

Web'in ev defteri dili korunur, mobil için yeniden ölçeklenir:

| Web motifi | Mobil karşılığı |
|---|---|
| Grafik kâğıt arka plan | `LedgerBackground` CustomPainter (44 px ızgara) |
| Çizgili defter sayfası | `LedgerSheet` (çizgiler + sert gölge) |
| Fiş tape kenarı | `ReceiptTape` (zikzak ClipPath) |
| Kâğıt damga | `StampLabel` (Türkçe büyük harf, kesikli çerçeve) |
| Zarf kartı | `EnvelopeCard` (katlama çizgisi) |
| Sol menü | Alt navigasyon + çekmece |
| Recharts | Özel `DonutChart` / `SimpleBarChart` / `ComparisonBars` |
| Çocuk lite modu | `AppPalette.kidLight/kidDark` + çocuk navigasyonu |

- Para: `1.250,50 ₺` (kuruş bazlı `int`, float yok).
- Tarih: `gg.aa.yyyy`, saat `ss:dd`, Europe/Istanbul (sabit UTC+3).
- Dokunma hedefleri en az 44×44; ana butonlar 52 px.
- `prefers-reduced-motion` yerine Flutter'ın varsayılan kısa geçişleri
  kullanılır; ağır animasyon yoktur.

---

## 4. Web ↔ mobil özellik eşitliği

| Web yüzeyi | Mobil yüzey | Not |
|---|---|---|
| `/login`, `/register`, demo seçici | `LoginScreen`, `RegisterScreen` | 6 demo persona, tek dokunuşla giriş |
| `/dashboard` | `DashboardScreen` | Özet, koç notu, zarflar, hedefler, projeksiyon, benchmark, paylaşım |
| `/transactions` | `TransactionsScreen` | Tek işlem, tekrarlayan, fiş OCR + onay + geçmiş, düzenle/sil |
| `/income-expense` | `IncomeExpenseScreen` | Tarih aralığı, tür, aylık ayrım, donut, tekrar analizi |
| `/goals` (Hedefler) | `GoalsScreen` | Birikim/tasarruf oluşturma, hızlı şablonlar, detay, katkı, durum |
| `/goals?sekme=zarflar` | `GoalsScreen` (Zarflar) | Zarf oluştur/limit güncelle/sil, durum listesi |
| `/learn` | `LearnScreen` | 17 ders, seviye sekmeleri, özel ders, haftalık quiz |
| `/chat` | `ChatScreen` | SSE, araç izi, grafik/görsel/DOCX, onay kartı, TTS/STT |
| `/chat/history` | `ChatHistoryScreen` | Liste, mesaj detayı, sürdür, sil |
| `/family` | `FamilyScreen` | Ebeveyn özeti, üye kartları, ekle/düzenle/kaldır, profile geç |
| `/account` | `AccountScreen` | Profil, şifre, tema, haftalık e-posta, ZIP export, hesap silme |
| `/account/memory` | `MemoryScreen` | Koç hafızası listesi + silme |
| Bildirim merkezi | `NotificationBell` | Kapsamlı `/api/insights`, kapat + geri al |
| Aylık DOCX rapor | Sohbet rapor kartı | Auth'lu indirme + OS paylaşımı |
| Sesli koç | `ChatScreen` mikrofon/headphones | STT → mevcut ajan → TTS |

### Bilinçli mobil adaptasyonlar

1. **Gemini Live realtime taşıma katmanı** mobilde uygulanmadı. `/api/voice/session`
   çağrılır; sağlayıcı ne olursa olsun sesli sohbet **STT → mevcut scoped
   chat/agent → TTS** zinciriyle çalışır. Ajan araçları, onay kartları ve
   konuşma geçmişi web ile aynıdır; yalnızca gerçek zamanlı ses taşıması
   farklıdır.
2. Sesli oturumda otomatik VAD yerine **bas-konuş** kullanılır; her tur
   kaydedilir, metne çevrilir, gönderilir ve yanıt sesli okunur.
3. Grafikler Recharts yerine özel painter'larla çizilir; veri şeması aynıdır.
4. DOCX/ZIP indirme tarayıcı indirmesi yerine geçici dosya + OS paylaşım
   sayfası olarak sunulur.
5. JWT hackathon kolaylığı için `shared_preferences`'ta tutulur. Üretimde
   Keychain/Keystore (`flutter_secure_storage`) kullanılmalıdır.
6. Yerel HTTP demo için iOS ATS ve Android cleartext izinleri açıktır.
   Üretimde HTTPS kullanılmalı ve bu izinler kaldırılmalıdır.

---

## 5. Çalıştırma

### Ön koşullar

- Flutter 3.47+ / Dart 3.13+
- Xcode (iOS) veya Android Studio/SDK
- Çalışan backend: `make dev` veya `docker compose up -d --build`
- Migration + demo seed (ilk kurulumda):
  ```bash
  docker compose exec -T backend uv run alembic upgrade head
  docker compose exec -T backend uv run python -m app.workers.demo_seed
  ```

### iOS simülatörü

```bash
cd mobile
flutter pub get
flutter run -d "iPhone 16"
```

Varsayılan API adresi `http://localhost:8000`'dir.

### Android emülatörü

Varsayılan API adresi `http://10.0.2.2:8000`'dir (host makineye köprü).

```bash
cd mobile
flutter run -d emulator-5554
```

### Fiziksel cihaz / farklı sunucu

Giriş ekranındaki **Sunucu adresi** (DNS ikonu) ile API adresini değiştir:

```
http://192.168.1.20:8000
```

veya derleme sırasında:

```bash
flutter run --dart-define=API_BASE_URL=https://api.ornek.com
```

---

## 6. Doğrulama

Bu port için çalıştırılan kontroller:

```bash
cd mobile
flutter analyze
# No issues found!

flutter test
# 32 tests passed

flutter build ios --simulator --no-codesign
# ✓ Built build/ios/iphonesimulator/Runner.app
```

Test kapsamı:

- `test/tl_format_test.dart`: ₺ biçimi, kuruş ayrıştırma, tarih/saat,
  yüzde, Türkçe büyük/küçük harf.
- `test/api_client_test.dart`: bearer token, Türkçe hata eşleme, SSE frame
  çözümleme, model ayrıştırma.
- `test/widget_test.dart`: ledger/fiş/damga bileşenleri, segment kontrolü,
  Markdown, donut grafik, çocuk paleti.
- `test/app_smoke_test.dart`: uygulama açılışı, demo persona listesi,
  ebeveyn girişi → panel, çocuk girişi → çocuk navigasyonu/paleti.

Web tarafı bu portta değiştirilmedi; `git diff main -- frontend backend`
boş kalmalıdır.

---

## 7. Sınırlamalar ve sonraki adımlar

- Gerçek Gemini Live WebSocket taşıması (mobil) — şimdilik cascade.
- Otomatik VAD / kesintisiz sesli döngü — şimdilik bas-konuş.
- JWT için Keychain/Keystore.
- Push bildirim ve arka plan insight worker (web kapsamıyla aynı: yok).
- Mağaza imzalama, app icon/splash, TestFlight/Play Internal testing.
- Widget/golden testlerin genişletilmesi ve gerçek cihazda mikrofon/kamera
  duman testi.
