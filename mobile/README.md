# Cüzdan Koçu — Mobil İstemci (Flutter)

Türk aileleri için proaktif finans koçu **Cüzdan Koçu**'nun Dart/Flutter mobil
uygulaması. Web istemcisi (`../frontend`, Next.js) ile aynı FastAPI backend'ini
ve aynı kapsamı kullanır; tasarım dili web'deki "sıcak defter" temasından
mobil dokunma kalıplarına uyarlanmıştır.

## Özellikler (web ile birebir kapsam)

- **E-posta + şifre girişi / kaydı** ve demo hesap seçici (Yılmaz ailesi)
- **Panel:** gelir/gider/denge kartları, geçen ay karşılaştırması, ay sonu
  projeksiyon bandı, kategori dağılımı (pasta), zarf şeridi, aylık özet
  paylaşım kartı, "benzer ailelere göre" yaklaşık benchmark kartı
- **Proaktif koç:** insight banner'ları, önem derecesi renkleri, aksiyon
  etiketi, 5 sn geri almalı kapatma, zil ikonu + bildirim merkezi
- **İşlemler:** arama + tür filtresi, ekle/düzenle/sil, Türkçe tutar girişi
  (`247,50`), tarih-saat seçimi
- **Gelir/Gider detay:** gelir-gider karşılaştırma grafiği, kategori
  dağılımı, tekrarlayan ödemeler (aylık karşılık + sonraki tarih)
- **Hedefler:** tasarruf hedefi (kategori + %azaltma) ve birikim hedefi
  (tutar + tarih), duraklat/yeniden başlat/tamamla/sil, manuel katkı,
  ilerleme + taktikler, "Koçtan plan iste" sohbet aktarımı
- **Zarflar:** hazır + özel zarflar, bütçe güncelleme, güvenli günlük
  harcama önerisi, zarf silme (işlemler korunur)
- **Fişlerim:** kamera/galeriden fiş yükleme → Vision OCR → kalem listeli
  onay diyalogu → işlem olarak kayıt (Maks 5 MB)
- **Sohbet:** SSE streaming, tool izi (çipler), sohbet içi grafik
  (bar/pie/aylık), koç illüstrasyonu (image event), onay kartları (veri
  değiştiren araçlar için açık onay), fiş eki, sohbet geçmişi (sürdürme +
  silme)
- **Sesli koç:** mikrofon kaydı → `/api/stt` transkripsiyon, yanıtlar için
  `/api/tts` seslendirme (çocuk modunda otomatik açık). Web'in Gemini Live
  gerçek zamanlı oturumu yerine mobilde her turda kaydet→çöz→yanıtla→oku
  zinciri kullanılır (web'in OpenRouter modu ve Gemini geri dönüş yoluyla
  aynı deneyim).
- **Dersler (Finans Okulu):** hazır ders başlıkları, konu/seviye/süre/örnek/
  quiz/görsel tercihli anlık özel ders, haftanın mini quizi
- **Aile:** parent-only finans özeti (üye bazlı kategori kırılımı), çocuk
  hesabı ekleme/düzenleme/silme, family-switch (aktif profil), "kendime dön"
- **Hesap:** profil düzenleme (ad, e-posta, seviye, şifre), koç hafızası
  görüntüleyici (listele/sil), veri dökümü (ZIP paylaş), tek butonla hesap
  silme, tema değiştirme (açık/koyu/sistem)
- **Çocuk lite modu:** `age_status='minor'` olan aktif profilde arayüz
  otomatik sadeleşir (Cüzdanım, Hareketler, Koç, Hedefim, Öğren, Profilim)

## Kurulum

```bash
cd mobile
flutter pub get

# Yerel backend'e bağlan (Android emülatör varsayılanı 10.0.2.2:8000)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000

# iOS simülatör / gerçek cihaz (host IP'n ile)
flutter run --dart-define=API_BASE_URL=http://192.168.1.25:8000
```

Backend kurulumu için repo kökündeki [`SETUP.md`](../SETUP.md) ve
[`Makefile`](../Makefile) kullanılır (`make up`, `make migrate`, demo seed).

> Not: `API_BASE_URL` verilmezse varsayılan `http://10.0.2.2:8000`'dir
> (Android emülatörün host köprüsü). Üretimde HTTPS bir backend adresi
> vermen yeterli; cleartext/ATS ayarları yalnızca yerel geliştirmeyi
> kolaylaştırmak için açıktır.

## Mimari

```
lib/
├── main.dart / app.dart / router.dart     # MaterialApp + go_router
├── core/
│   ├── config.dart                        # API_BASE_URL (dart-define)
│   ├── theme/                             # OKLCH→sRGB palet, açık/koyu tema
│   ├── format/tr_format.dart              # 1.250,50 ₺ / 15.05.2026
│   └── category_groups.dart               # kategori ↔ tür eşleme
├── data/
│   ├── api_client.dart                    # Bearer + Türkçe hata + SSE + multipart
│   ├── session_store.dart                 # token + aktif profil (SharedPreferences)
│   ├── models/                            # backend şemaları
│   └── repositories/                      # auth, işlem, hedef, aile, sohbet...
├── providers/                             # Riverpod: session, tema, veri
├── features/
│   ├── auth/ dashboard/ transactions/ income_expense/
│   ├── goals/ envelopes/ learn/ chat/ receipts/
│   ├── family/ account/ notifications/ shell/
└── widgets/                               # kart/grafik/boş-durum bileşenleri
```

Durum yönetimi Riverpod, yönlendirme go_router, grafikler fl_chart,
seslendirme audioplayers + record paketidir.

## Doğrulama

```bash
flutter analyze   # 0 sorun
flutter test      # format + SSE ayrıştırıcı + widget testleri
flutter build web # hızlı tam derleme kontrolü (isteğe bağlı önizleme)
```

Mobil hedefler Android ve iOS'tur; `web` platformu yalnızca hızlı derleme
kontrolü ve tarayıcı önizlemesi için tutulur — ürünün web istemcisi
`../frontend` içindeki Next.js uygulamasıdır.
