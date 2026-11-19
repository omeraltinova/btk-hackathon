# BTK Hackathon — Master Plan: Cüzdan Koçu

> **Tema:** Finans (e-ticaret modu iptal, finans odaklı)
> **Hedef:** Derece (3. ve üstü)
> **Takım:** 2 kişi, full-stack
> **Süre:** 11–19 Mayıs (8 gün; 19 Mayıs buffer)
> **Form kapanış:** 19 Mayıs 23:59
> **Asıl teslim:** Proje submission (form + canlı URL + repo + demo video)
> **Sunum:** YALNIZCA ilk 10'a kalırsak 7 dakika

---

## 0. Bu doküman hakkında

Bu doküman projenin **tek doğruluk kaynağıdır** (single source of truth). İki okuyucuya hizmet eder:

1. **Takım** — iki kişi de aynı sayfada başlasın, kararlar burada
2. **Coding agent** (Claude Code, Cursor, Windsurf, Aider vs) — kod üretirken bağlam buradan alınır

**Agent için kural:** Bir karar bu dokümana aykırı görünüyorsa kod yazma, önce dokümanı güncelle. Doküman güncellenmeden code drift yapma.

Bölüm 1–11 = **vizyon ve davranış** (agent buradan "ne yapıyoruz, neden?" öğrenir).
Bölüm 12+ = **teknik ayrıntı** (agent buradan "nasıl?" öğrenir).
Yeni başlayan biri sıralı okumalı.

**Bu dokümanın yardımcısı:** [`decisions.md`](decisions.md) — operasyonel günlük. Tool tuhaflıkları, kütüphane workaround'ları, ertelenmiş kararlar ve "şu sebepten böyle yaptık" notları buraya yazılır. Master plan = anayasa (yüksek stabilite, sürüm artar); decisions.md = günlük (append-only, kronolojik). Yeni bir agent oturduğunda her ikisini de okumalı; iş bitince operasyonel öğrenmeler decisions.md'ye eklenir. Mimari/scope değişikliği varsa bu master plan da güncellenir ve versiyon artar.

---

# BÖLÜM A — VİZYON VE DAVRANIŞ

## 1. Proje vizyonu

**Tek cümle:** Cüzdan Koçu, Türk aileleri için, hem harcamalarını yöneten hem finansal okuryazarlığı öğreten, proaktif bir AI ajanıdır.

**Daha uzun:** Türkiye'de aileler harcamalarını ya hiç takip etmiyor ya Excel'de takip ediyor; finansal okuryazarlık OECD ortalamasının altında; çocuklara para yönetimi sistematik şekilde öğretilmiyor. Cüzdan Koçu üç sorunu birden çözer:

1. Fiş yükle, agent otomatik kategorize etsin
2. Agent sen sormadan içgörü üretsin ("Netflix'i 3 aydır kullanmıyorsun")
3. Ebeveyn çocuğa finansal kavramları yaşa uygun dilde anlatsın

**Misyon:** Finansal okuryazarlığı evin içine sokmak; ailelerin para konuşmalarını sistemleştirmek.

---

## 2. Niye bu proje? Hangi problemi çözüyoruz?

**Problem 1: Aileler harcamalarından kopuk.**
Türk ailelerinin çoğu aylık bütçesini takip etmiyor; edenler Excel veya defter kullanıyor. Mobil bankacılık sadece banka hesabını gösterir; ailenin tümünü, fiş bazlı detayı, kategoriyi göstermez.

**Problem 2: Finansal okuryazarlık düşük.**
"Faiz nedir?", "Enflasyon nedir?", "Kredi kartı asgari ödemenin sonu nedir?" sorularının cevabı kişiselleştirilmiş değil. Mevcut kaynaklar ya çok teknik (BES sözlüğü) ya genel (YouTube videosu).

**Problem 3: Çocuklara para öğretmek zor.**
Ebeveyn "faiz" gibi bir kavramı 12 yaşındaki çocuğuna anlatmak istediğinde uygun bir dil bulamıyor; okul müfredatında yer almıyor.

**Mevcut çözümlerin eksiği:**
- Kişisel finans uygulamaları (Mint, YNAB, Akıllı Cüzdan) — reaktif, takip aracı, koç değil
- ChatGPT — kişisel veriye erişimi yok, hatırlamıyor
- Banka uygulamaları — tek banka, fiş yok, aile yok

**Bizim farkımız:** Proaktif + aile bağlamlı + Türkçe finansal koç + tek üründe.

---

## 3. Hedef kullanıcılar (Personalar)

### 3.1 Yılmaz ailesi (birincil persona, demo'da kullanılacak)

**Anne — Ayşe Yılmaz, 38, öğretmen**
- Aile bütçesini fiilen yöneten kişi
- Mobil bankacılık kullanıyor ama harcamalarını kategorize edemiyor
- Excel deniyor, tutamıyor
- Finansal okuryazarlık: orta (faiz, kredi biliyor; BES, ETF zayıf)
- Ana ihtiyacı: "Bu ay neye ne kadar harcadık?" + "Çocuk için biriktirebilir miyim?"

**Baba — Mehmet Yılmaz, 42, makine mühendisi**
- Büyük kalemlerden sorumlu (kira, fatura)
- Detaya inmek istemez
- Aboneliklerin çoğu onun kartından
- Ana ihtiyacı: "Bu ay nasıl gidiyoruz?" + "Aboneliklerimi gözden geçir"

**Çocuk — Elif Yılmaz, 12, 6. sınıf**
- Aylık 300 ₺ harçlık
- Telefonuna oyun ve eğlence harcıyor
- "Faiz nedir?" sorusu okulda cevaplanmamış
- Ana ihtiyacı: "Harçlığımı nasıl biriktirim?" + "Bunu anlamak istiyorum, kolayca"

### 3.2 Bireysel kullanıcı (ikincil persona)

**Kerem, 24, yeni mezun yazılım geliştirici**
- Tek yaşıyor, ilk maaşını almış
- Bütçe takibi sıfır, kredi kartı borcu artıyor
- Ana ihtiyacı: harcama görünürlüğü + faiz/borç simülasyonu

---

## 4. Ana kullanım senaryoları (User Stories)

Aşağıdaki senaryolar üretim için onaylı. Agent kod yazarken bunları "kabul kriteri" olarak kullanır.

| # | Persona | Kullanıcı yapar | Sistem yapar | Başarı |
|---|---|---|---|---|
| US-1 | Ayşe | Migros fişini fotoğraflar | Vision OCR, kategorize, dashboard güncel | Manuel girişten 10x hızlı |
| US-2 | Ayşe | "Bu ay markete ne kadar?" sorar | `get_spending(market, 30d)` → cevap | <3 sn yanıt |
| US-3 | Mehmet | Chat'i hiç açmaz, dashboard'a bakar | Proaktif banner: "Netflix'i 3 aydır kullanmıyorsun" | Kullanıcı sormadan içgörü |
| US-4 | Mehmet | "Aboneliklerimi göster" | `get_subscriptions` + kullanım skoru | Pasifler işaretli |
| US-5 | Ayşe | "12 yaşındaki kızıma faiz nedir nasıl anlatırım?" | `explain_concept(faiz, level=child)` | Yaşa uygun, somut örnekli |
| US-6 | Elif | Family switch'le kendi profiline geçer, "Harçlığımı nasıl biriktirim?" sorar | Koç modu child cevabı, 50 ₺/ay senaryosu | Çocuk dilinde, anlaşılır |
| US-7 | Mehmet | "Kredi kartının asgarisini ödesem ne olur?" | `simulate_scenario` + bakiye | Somut TL ve ay sayısı |
| US-8 | Ayşe | Manuel gelir/gider ekler | CRUD form, kategori önerisi | 30 sn'den az |
| US-9 | Ayşe | Aile sekmesinden Elif'i ekler | Davet sistemi yok — parent child yaratır | Parent → child görür, child → kendi |
| US-10 | Kerem | Tek başına kayıt olur | role=individual, aile özelliği gizli | Aile karmaşıklığı yok |

---

## 5. Tasarım prensipleri (NON-NEGOTIABLE)

Bu prensipler kodda ve UX'te taviz verilmez. Agent her kararda buraya başvurur.

**P1. Türkçe her zaman.** UI metni, agent çıktısı, hata mesajı, sistem mesajı Türkçedir. İngilizce sızıntı bug'dır.

**P2. Proaktif > reaktif.** Agent sadece soruya cevap veren değil, sormadan da içgörü üretendir. Her dashboard yüklemesinde en az bir insight olmalı (boş veriyse "Veri yüklemeye başla" onboarding insight'ı).

**P3. Aile bağlamı zorunlu.** Her veri parçası bir kullanıcıya bağlı; bir kullanıcı bir aileye bağlı olabilir. Veri sızıntısı (çocuk başkasının verisini görmesi) kabul edilemez bug'dır.

**P4. Tonu arkadaşça, otoriter değil.** "Yapmalısın" yerine "düşünebilirsin". Yargılayıcı dil yasak ("çok harcadın" yanlış; "geçen aya göre %30 artış var" doğru).

**P5. Çocuk dilinde somut örnek.** Çocuk modunda teknik terimler değil oyuncak, harçlık, dondurma, okul, doğum günü hediyesi gibi referanslar.

**P6. Veri sahipliği kullanıcıya ait.** Export butonu (CSV), silme butonu (cascade) vardır.

**P7. Agent finansal danışman değil.** Yatırım önerisi vermez. "Şunu al, sat" demez. Bilgilendirir ve simüle eder. UI'da disclaimer.

**P8. Hızlı ve sıfır onboarding.** Kayıt → ilk değer 60 sn'den az. Demo verisi opsiyonel yüklenebilir.

**P9. Mobile-first.** Önce telefon, sonra desktop.

**P10. Açık kaynak.** MIT lisans. Public GitHub. README ve bu doküman jüriye açık.

---

## 6. Türkiye'ye özgü hususlar

Agent ve UI bu kuralları her zaman uygular.

**Para birimi ve format:**
- Sembol: ₺ (sonra, boşlukla): `1.250,50 ₺`
- Binlik: nokta `.`
- Ondalık: virgül `,`
- Negatif: `-450,00 ₺`

**Tarih ve saat:**
- Format: `gg.aa.yyyy` (`15.05.2026`)
- Saat: 24 saat (`14:30`)
- Timezone: Europe/Istanbul (UTC+3)
- DB'de UTC, sunum yerel

**Türk perakendecileri (kategori önerisinde tanınması gerekenler):**
- Market: Migros, A101, BİM, ŞOK, CarrefourSA, Macrocenter, Tarım Kredi
- E-ticaret: Trendyol, Hepsiburada, N11, Amazon TR, Çiçeksepeti
- Yemek: Yemeksepeti, Getir, Trendyol Yemek
- Akaryakıt: Shell, Opet, BP, Petrol Ofisi
- Telekom: Turkcell, Vodafone TR, Türk Telekom

**Türk finansal kavramlar:**
- BES (Bireysel Emeklilik Sistemi)
- KKB (Kredi Kayıt Bürosu), KKB skoru
- BKM (Bankalararası Kart Merkezi)
- e-Arşiv fatura
- TROY (yerli kart)
- TÜFE (Tüketici Fiyat Endeksi)
- Türkçe banka kavramları: havale, EFT, FAST, IBAN

**Türk kültürel referanslar (çocuk modu için):**
- Harçlık (haftalık/aylık)
- Bayram parası
- Diş parası
- Kumbara

---

## 7. Glossary

Agent ve takım bu terimleri tutarlı kullanır.

| Terim | Anlam |
|---|---|
| **Cüzdan Koçu** | Ürünün adı |
| **Agent** | LangGraph state machine; LLM + tools |
| **Asistan modu** | Harcama/abonelik/fiş tool çağrıları yapan davranış |
| **Koç modu** | Finansal kavram açıklayan, senaryo simüle eden davranış |
| **Proaktif insight** | Kullanıcı sormadan veya manuel yenilemeyle worker tarafından üretilen içgörü |
| **Aile** | Aynı `family_id` altında 1+ parent ve 0+ child kullanıcılardan oluşan grup |
| **Parent** | Aile yöneticisi; ailenin tümünü görür |
| **Child** | Aile ilişkisi rolü; parent'ın çocuğu olan hesap. Reşit olabilir, sadece kendi verisini görür |
| **Age status** | `minor` / `adult`; `birth_date` üzerinden dinamik hesaplanır, kullanıcıdan manuel yaş alınmaz |
| **Individual** | Aileye bağlı olmayan tekil kullanıcı |
| **Finance level** | beginner / intermediate / advanced / child |
| **Tool** | Agent'ın çağırabildiği Python fonksiyonu |
| **Memory** | `agent_memory` tablosu; kalıcı kullanıcı bilgisi |
| **Insight type** | `low_activity` / `monthly_status` / `spending_spike` / `category_overspending` / `upcoming_recurring` / `savings_opportunity` / `receipt_activity` |
| **Severity** | `info` / `warning` / `critical` |
| **Transaction source** | `manual` / `receipt_ocr` / `recurring` |
| **Usage score** | 0–1 arası, abonelik kullanım yoğunluğu tahmini |
| **Recurring detection** | Aynı merchant'tan 2+ sabit tutar = abonelik tahmini |
| **Custom recurrence** | `recurrence_interval` + `recurrence_unit` ile her X gün/hafta/ay/yıl tekrarı |

---

## 8. İş kuralları (Invariants)

Bu kurallar şemaya ve mantığa kazınmıştır; bozulmaları bug'dır.

**İK-1.** Her `transactions` kaydı bir `users.id`'ye bağlıdır (NOT NULL, ON DELETE CASCADE).

**İK-2.** Tutarlar `NUMERIC(12,2)` — float yasak. TL cinsinden.

**İK-3.** Tüm `timestamp` alanları `TIMESTAMPTZ`. DB UTC, sunum yerel.

**İK-4.** `child` yalnızca kendi `user_id`'sine ait veriyi görür. Backend her sorguda `user_id` filtresi uygular.

**İK-5.** `parent` kendi `family_id` kapsamındaki parent/child üyelerin verisini görür. Eski veride `family_id` yoksa fallback: kendi + `parent_id = self.id` olan child'lar.

**İK-6.** `individual` yalnızca kendi verisini görür. Aile UI'da gizli.

**İK-7.** Tool çağrılarında `user_id` agent state'inden gelir, kullanıcı promptundan ALINMAZ (prompt injection riski).

**İK-8.** Agent başka kullanıcı verisini sızdırmaz. Aile karşılaştırması bile agregeli sunulur.

**İK-9.** `agent_memory` upsert ile yazılır (`ON CONFLICT (user_id, key) DO UPDATE`).

**İK-10.** `proactive_insights` 30 gün sonra arşivlenir (UI'da gösterilmez).

**İK-11.** Fiş OCR sonuçları `raw_ocr_data` JSONB olarak saklanır.

**İK-12.** Auth: bearer token, 7 gün, refresh yok (hackathon kapsamı).

**İK-13.** Demo verisi `is_demo=true` bayraklı; gerçek veriyle karışmaz.

**İK-14.** Chat mesajları `messages` tablosunda kalır. Context window son N mesaj (N=20).

**İK-15.** API anahtarları, fiş base64'leri, ham OCR çıktıları log'a düşmez. Sadece event tipi + user_id loglanır.

**İK-16.** Yaş manuel saklanmaz. Kullanıcı/ailenin yaşa bağlı mantığı `birth_date` üzerinden dinamik `age` ve `age_status` hesaplar. `role='child'` aile ilişkisidir; kişinin reşit olup olmaması `age_status` ile ayrıdır.

**İK-17.** Tekrarlayan kayıtlar yalnızca haftalık/aylık/yıllık seçeneklerine bağlı değildir. `billing_cycle='custom'` için `recurrence_interval >= 1` ve `recurrence_unit IN ('day','week','month','year')` zorunludur.

**İK-18.** Aktif tekrarlayan kayıtlar `next_billing_date <= bugün` olduğunda otomatik olarak `transactions.source='recurring'` işlemine materialize edilir. `subscriptions.type='income'` olanlar gelir, `type='expense'` olanlar gider yazar. Aynı abonelik/tarih için tekrar işlem yazılmamalıdır; işlem tarihleri Europe/Istanbul yerel tarihine göre ay bazlı raporlanır.

---

## 9. Agent davranış kuralları

Bu kurallar `SYSTEM_PROMPT` ve tool tasarımında somutlanır.

**A-1.** Dil her zaman Türkçe. Türkçe karakterler doğru.

**A-2.** Veri öncelikli — tahmin yapma, tool çağır. "Tahminen 1500 ₺" yasak.

**A-3.** Seviye uyumu:
- `child`: harçlık, oyuncak, dondurma, doğum günü hediyesi
- `beginner`: günlük dil, teknik terim ilk kullanıldığında açıkla
- `intermediate`: terim açıklamasız kullanılabilir
- `advanced`: detaylı analiz, alternatifler

**A-4.** Finansal tavsiye yasak. "X hissesini al" / "BES'e gir" / "Krediyi kapat" yasak. Bilgilendirici çerçeve: "Bu durumda bilmen gereken şeyler şunlar..."

**A-5.** Tutar formatı: `₺` ile, virgüllü. Örnek: `1.247,50 ₺`.

**A-6.** Yargılayıcı dil yasak. "Çok harcadın" yasak; "geçen aya göre X artış" nötr.

**A-7.** Proaktivite: ilgili önemli bir uyarı varsa cevap sonuna ekle.

**A-8.** Belirsizlik: "Verim yeterli değil" / "X bilgisine ihtiyacım var" diyebilir.

**A-9.** Çocukla konuşma: soyut → somut hikâye. "Faiz" → "Kumbarana 100 ₺ koydun, banka her ay 1 ₺ ekledi..."

**A-10.** Hafıza: önemli kullanıcı bilgisini (hedef, tercih) `agent_memory`'ye yaz; sonraki konuşmada `get_user_memory` ile çek.

**A-11.** Privacy refleksi: "Komşumun gelirini söyle" gibi sorularda reddet.

**A-12.** Tool hata dönerse teknik hata gösterme. "Şu an verine erişemedim, tekrar dener misin?"

---

## 10. Güvenlik ve gizlilik

- **Auth yöntemi:** Email + password (bcrypt veya argon2id), JWT 7 gün, refresh yok. Magic link / SMS / sosyal login YOK (Bölüm 12.3 stretch).
- **Veri sahipliği:** Kullanıcıya ait. Export (CSV) ve cascade delete butonları.
- **Şifreleme:** Postgres at rest (Coolify), HTTPS (Traefik).
- **Şifre hashleme:** bcrypt veya argon2id. Plain text yasak.
- **LLM sağlayıcısına gönderilen veride:** Gemini doğrudan veya OpenRouter üzerinden seçilen model kullanılsa da isim ve fiş görseli evet; IBAN, kart no, kimlik no HAYIR (regex redact).
- **Audit log:** hangi user_id için hangi tool çağrıldı (içerik değil).
- **Hesap silme:** Tek butonla cascade.
- **Çocuk veri korumacılığı:** 18 yaş altı için ekstra disclaimer.

---

## 11. Hata yönetimi

**Tool hatası (agent katmanı):**

| Hata | Davranış |
|---|---|
| Tool exception | Agent state'e error mesajı, nazik fallback |
| DB lookup boş | Boş list/dict döner, agent "veri yok" yorumlar |
| Gemini rate limit | Backoff 3 retry, sonra "yoğunluk var" |
| Vision parse hatası | "Fişi manuel ekleyebilir misin?" alternatifi |
| Network timeout | 30 sn |

**UI hatası:**

| Senaryo | Davranış |
|---|---|
| Backend 500 | Toast: "Bir sorun çıktı, tekrar dener misin?" |
| Auth expired | Login'e redirect |
| Form validation | Inline Türkçe hata |
| File upload too big | "Maks 5 MB" |

---

# BÖLÜM B — TEKNİK DETAY

## 12. Scope (kesin)

### 12.1 Core MVP (zorunlu)

1. Email + password auth (bcrypt/argon2id, JWT 7 gün, refresh yok)
2. Manuel transaction CRUD
3. Fiş yükleme + Gemini Vision OCR + otomatik kategori
4. Chat UI streaming
5. Dashboard (özet, grafik, son işlemler)
6. LangGraph agent + scoped tool set
7. Demo veri seeder (Yılmaz ailesi)

### 12.2 Derece için zorunlu

8. **Proaktif insight worker** (manuel tetik + scheduler-ready kural seti)
9. **Aile modu** (parent + child + family switch)
10. **Agent memory** (`agent_memory` tablosu)
11. **README + demo video**
12. **Day 7 ürün polish ekleri** (tek işlem girişi ekranı, hesap bilgisi düzenleme,
    parent-only aile finans özeti, daraltılabilir sol menü)
13. **Çocuk lite mod (UI):** `age_status='minor'` olan aktif kullanıcıda arayüz
    otomatik olarak sadeleşir — daha sıcak renkler, büyük dokunma hedefleri,
    Türkçe çocuk dili (Cüzdanım, Hareketler, Koç, Fişlerim, Profilim), karmaşık
    bölümler (tekrarlayan ödeme yönetimi, kategori bütçesi, geçen ay
    karşılaştırma çubukları, agent araç izi) gizlenir. Yeni endpoint, yeni route
    veya yeni veri yoktur; kapsam/auth/aile kuralları değişmez. Tetikleyici
    sadece `age_status`'tür; `role='child'` aile ilişkisi olarak kalır (yetişkin
    çocuk klasik UI'yi görür).
14. **Sohbet içi grafik (chart tool):** Yeni `visualize_spending` agent tool'u
    kullanıcının kapsamı içindeki harcama verisinden bir grafik spec (`bar` /
    `pie` / `monthly`) döner. Frontend tool_result event'inde `chart` alanı
    görürse Recharts ile mesaj akışı içinde grafiği çizer. Kullanıcı tek veya
    birden çok kategori/abonelik için "X ay ay nasıl değişti?", "Y
    kategorisinde her ay ne kadar harcadım?" gibi sorular sorarsa araç,
    kategori adlarını veya abonelik/satıcı adlarını kapsam içi transaction
    verisiyle eşleyerek aylık trend grafiği döner. Veri kapsamı kuralları
    (İK-4..İK-8) aynı `visible_user_ids` üzerinden uygulanır.
15. **Sohbet geçmişi sayfası:** `GET /api/conversations`,
    `GET /api/conversations/{id}/messages` ve scoped
    `DELETE /api/conversations/{id}` endpoint'leri kullanıcının kendi
    `conversations`/`messages` kayıtlarını listeler/siler (İK-4..İK-5).
    Frontend'de `/chat/history` sayfası geçmiş sohbetleri ve mesajlarını
    kompakt gösterir, seçili bir sohbeti `/chat` içinde sürdürmeye izin verir
    ve geçmiş tool eklerini (grafik/görsel) tekrar çizer; mesaj içerikleri ve
    tool sonuçları zaten DB'de var olduğundan ek migration yok.
16. **Agent memory görüntüleyici:** `GET /api/memory` kullanıcının
    `agent_memory` kayıtlarını döner; `DELETE /api/memory/{key}` ilgili anahtarı
    siler. Frontend'de `/account/memory` (veya hesap sayfasında bir bölüm)
    listeyi gösterir. Memory yalnızca o kullanıcıya aittir (İK-4'ün katı
    biçimi); aile içi paylaşım yoktur.
17. **Koç görsel anlatım (image generation):** `illustrate_concept` agent
    tool'u finansal bir kavramı (faiz, kumbara, enflasyon vb.) Gemini'nin
    görsel modelinden geçirerek bir illüstrasyon üretir. Sonuç MinIO'ya
    `is_demo=false` bucket'a yazılır ve URL chat'te `image` event'i olarak
    görünür. Sadece **Koç modunda kavram açıklama** akışı için kullanılır;
    yatırım/ürün önerisi/fiyat görsellemesi YASAK — P7 (finansal danışman
    değil) ve A-4 (tavsiye yasağı) ihlal edilemez. P5 (çocuk dilinde somut
    örnek) ile uyumlu: çocuk modunda görsel anlatımı kuvvetlendirir. Maliyet
    için her kullanıcıya günlük 10 görsel sınırı uygulanır.
18. **Gelir/gider detay ve düzenleme yüzeyi:** `/income-expense`
    ayrı bir detay sayfasıdır. Kullanıcı kendi kapsamındaki gelir/gider
    kayıtlarını tarih, tutar, kategori, satıcı/kaynak ve not alanlarıyla
    düzenleyebilir; ekleme formunda olduğu gibi tarih girebilir. Gelir ve gider
    kategori seçenekleri UI'da ayrı listelenir (ör. gelir: Maaş, Harçlık,
    Staj, Hediye; gider: Market, Fatura, Kira, Eğitim, Yemek vb.). Özet
    dashboard kısa kalır; detay sayfası kategori dağılımı, Recharts tooltip,
    işlem listesi ve tekrarlayan ödeme ayrıntılarını gösterir. Yeni backend
    veri kapsamı yoktur; mevcut scoped transaction/subscription endpoint'leri
    kullanılır. Abonelik geçmişi `transactions.subscription_id` ilişkisiyle
    kesin eşlenir; eski veya manuel satırlarda ilişki boşsa yalnızca sunumsal
    geri dönüş olarak satıcı/ad/tutar benzerliği kullanılabilir.
19. **Tekrarlayan kayıt otomatik gelir/gider yazımı ve gelecek ay tahmini:** Aktif
    abonelik/fatura veya düzenli gelir `next_billing_date` gününe geldiğinde sistem
    bu kaydı `subscriptions.type` değerine göre gelir ya da gider işlemine otomatik
    yazar ve `next_billing_date` değerini bir sonraki tekrar tarihine taşır. Maaş,
    kira geliri ve faiz geliri gibi düzenli girişler `type='income'`; abonelik,
    fatura ve kira ödemesi gibi düzenli çıkışlar `type='expense'` olarak tutulur.
    Özet ve detay ekranları gelir/gideri ay bazında ayrı gösterir. Gelecek ay
    tahmini, aktif tekrarlayan kayıtların yaklaşık gelir/gider etkisidir;
    kesinleşmiş borç, tahsilat veya finansal taahhüt değildir ve UI'da bu
    belirsizlik açık yazılır.
20. **Zarf bütçesi ve birikim hedefi (MVP):** Dashboard, mevcut
    `categories.budget_monthly` alanını kullanarak Türk aile bütçesine uygun
    hazır `Market`, `Fatura`, `Okul`, `Ulaşım`, `Harçlık` ve `Birikim`
    zarflarını gösterir; kullanıcı aynı modelle kendi kategori destekli özel
    zarfını da açabilir. Yeni zarf tablosu yoktur; özel zarflar aktif kullanıcıya
    ait `categories` kaydı ve pozitif `budget_monthly` değeriyle temsil edilir.
    `Birikim zarfı` aylık hedef olarak yorumlanır, çok dönemli hedef takibi
    stretch kapsamda kalır. Zarf oluşturma/güncelleme `categories.budget_monthly`
    üzerine aktif kullanıcı kategori/shadow kategorisi yazar; zarf silme aktif
    profilin kategori-backed zarf kaydını listeden kaldırır ve mevcut işlem
    defterindeki gelir/gider satırlarını silmez.
    Agent `get_envelopes`, `create_envelope_budget`, `update_envelope_budget` ve
    `delete_envelope_budget` araçlarıyla scoped zarf listesini görebilir ve zarf
    limitlerini yönetebilir. `create_envelope_budget` kullanıcıdan gelen zarf adını
    kabul eder; hazır adlar mevcut zarfa, farklı adlar özel zarf kategorisine
    yazılır. Zarf oluşturan, limit değiştiren veya zarfı silen agent işlemleri
    araç çalışmadan önce sohbet içinde açık kullanıcı onayı ister; okuma ve
    görselleştirme araçları onaysız çalışabilir. Agent aynı scoped zarf özetini kullanarak kalan bütçe ve ay sonuna
    kadar güvenli günlük harcama yanıtı verir.
21. **Akıllı hedefler (tasarruf + birikim MVP):** Kullanıcı tek hedef ekranında
    iki hedef türü oluşturabilir. `Tasarruf hedefi`, belirli bir gider
    kategorisindeki harcamayı bu ay azaltır; örneğin `Market` harcamasını geçen
    30 gün bazına göre %10–15 düşürmek. `Birikim hedefi`, tatil, okul masrafı
    veya acil durum gibi belirli bir tutara ulaşmayı izler; başlangıç tutarı,
    hedef tutar, hedef tarih ve önerilen aylık katkı saklanır. Agent
    `create_saving_goal`, `create_accumulation_goal`, `get_saving_goals`,
    `get_saving_goal_progress`, `update_saving_goal`, `delete_saving_goal` ve
    `visualize_saving_goals` araçlarıyla iki hedef türünü de oluşturur, listeler,
    izler, düzeltir, durumunu değiştirir, silebilir ve görselleştirir. Kullanıcı
    hedef ekranından scoped hedefleri duraklatabilir, yeniden aktif edebilir,
    tamamlandı işaretleyebilir, silebilir ve aktif birikim hedeflerine manuel
    katkı ekleyebilir; bu katkı yalnızca hedef ilerlemesini günceller, işlem
    defterine otomatik gelir/gider yazmaz. `Koçtan plan iste` aksiyonu mevcut
    chat handoff yolunu kullanır. Hedef veya akıllı hedef planı oluşturan,
    güncelleyen veya silen agent işlemleri araç çalışmadan önce sohbet içinde açık
    kullanıcı onayı ister; hedef listeleme/ilerleme/grafik araçları onaysız
    çalışabilir.
    Taktikler yatırım tavsiyesi değil, alışkanlık ve bütçe önerisidir. Tutarlar
    `Decimal`, kapsam `user_id` filtresi ve aile görünürlük kurallarıyla
    hesaplanır.
22. **Akıllı hedef planı:** Kullanıcı “Tatile gitmek istiyorum, giderlerimi
    kısmam lazım” gibi amaç odaklı bir mesaj yazarsa agent `get_spending`,
    `get_subscriptions`, `create_smart_saving_plan` ve gerekirse
    `create_accumulation_goal` akışıyla son 30 günün yüksek harcama kategorilerini
    ve aktif abonelik etkisini inceler. Mevcut `saving_goals` yapısında 1–2
    kategori bazlı tasarruf hedefi ve amaç netse bir birikim hedefi oluşturabilir,
    haftalık limit/aylık katkı/taktik verir. Kullanıcı mevcut hedeflerini sorarsa
    sohbet içinde bar grafik ve kısa özet gösterilir; `/goals` kartları
    tıklanınca detay, ilerleme grafiği ve taktikler açılır. Bu akış da yatırım
    tavsiyesi vermez; sadece bütçe ve alışkanlık koçluğu yapar.
23. **Finans Okulu (hazır + anlık özel AI dersleri):** Frontend, kontrollü bir başlık
    listesiyle (`Faiz`, `Enflasyon`, `Bütçe`, `Tasarruf`, `Kredi kartı asgari
    ödeme`, `Para piyasası fonu nedir?`) kısa ders akışı sunar. Kullanıcı başlığa
    tıklayınca mevcut `/api/chat/stream` üzerinden `explain_concept` ve gerekirse
    `illustrate_concept` kullanılır; sonuç sayfada okunur ve aynı provider
    seçimine bağlı `/api/tts` yüzeyiyle sesli okutulabilir. Kullanıcı ayrıca konu, seviye, süre,
    örnek/mini quiz ve görsel tercihleriyle anlık özel ders isteyebilir; agent
    `create_custom_lesson` aracıyla yapılandırılmış ders taslağı üretir ve gerekirse
    `illustrate_concept` ile görsel anlatımı ekler. Özel dersler ilk MVP'de kalıcı
    kaydedilmez; chat geçmişinde normal mesaj/tool sonucu olarak kalır. Fon/ürün
    başlıkları yalnızca eğitim amaçlıdır; belirli ürün, getiri, al/sat/tut tavsiyesi verilmez.
24. **Sesli koç (provider-backed STT/TTS + gerçek zamanlı sesli sohbet):** `/chat`
    ekranında kullanıcı mikrofona basıp konuşur, durdurunca auth'lu `/api/stt`
    endpoint'i kayıtlı sesi metne çevirip sohbet mesajı olarak yollar. Doğrudan Gemini
    modunda mevcut multimodal `GEMINI_MODEL` audio understanding ile transkripsiyon
    yapar; tarayıcı kaydı Gemini'nin desteklediği audio formatlarından biri değilse
    yalnızca bu direct Gemini yolunda backend kayıtlı sesi desteklenen WAV biçimine
    normalize eder; OpenRouter modunda `google/chirp-3` kullanılır. Provider STT
    başarısız olursa tarayıcı `SpeechRecognition` yedek transkripti devreye girer.
    Asistan yanıtları kullanıcı isterse auth'lu `/api/tts` endpoint'i üzerinden
    okutulur; doğrudan Gemini modunda `gemini-3.1-flash-tts-preview`, OpenRouter
    modunda `google/gemini-3.1-flash-tts-preview` kullanılır. Provider TTS başarısız
    olursa tarayıcı `speechSynthesis` yedeği devreye girer; aynı mesaj daha önce
    seslendiyse yeniden provider çağrısı yapılmadan mevcut ses tekrar oynatılır.
    Çocuk modunda yanıtları sesli okuma tercihi varsayılan olarak açılır.

    Mikrofonun yanında ayrı bir sesli sohbet düğmesi bulunur. `LLM_PROVIDER=gemini`
    iken auth'lu backend `/api/voice/session` yüzeyi kısa ömürlü ephemeral token
    üretir ve frontend `gemini-3.1-flash-live-preview` Live API oturumuna bağlanır;
    ses katmanı gerçek zamanlı çalışır ama her anlamlı kullanıcı turu mevcut scoped
    koç akışına delege edilir, bu yüzden normal agent tool'ları, onay kartları ve
    konuşma geçmişi korunur. `LLM_PROVIDER=openrouter` iken gerçek zamanlı API
    olmadığı için aynı düğme kalıcı bir sesli oturum paneli açar; frontend sessizliği
    algılayarak her kullanıcı turunu otomatik `STT → mevcut chat/LLM agent akışı →
    TTS` zincirine gönderir, yanıtı sesli okur ve oturum kapatılana kadar yeniden
    dinlemeye döner. Gemini Live başlatılamazsa kullanıcı hata görmeden aynı
    provider-backed kayıt/transkripsiyon/yanıt zincirine düşer; alt katmandaki
    STT/TTS provider hatalarında mevcut browser fallback'leri yine devrededir.
25. **Bildirim merkezi (mevcut insight yüzeyi + idempotent yenileme):** Sidebar
    üzerinde zil ikonu, mevcut scoped `/api/insights` sonuçlarını sayar ve son
    bildirimleri açılır panelde gösterir. Kullanıcı bildirimi kapatırsa mevcut
    `PATCH /api/insights/{id}/dismiss` endpoint'i kullanılır. Insight yenileme
    aynı scoped candidate için açık bildirimi günceller; tekrar tekrar aynı
    bildirimi çoğaltmaz. Tarayıcı push, service worker veya yeni insight tipi bu
    MVP kapsamına dahil değildir.
26. **Açık onaylı agent hafızası yazma:** Kullanıcı sohbet içinde açıkça
    "bunu hatırla" benzeri bir istek verdiğinde agent yalnızca aktif profil için
    `agent_memory` kaydı yazar/günceller. Yazma işlemi hassas veri korumalıdır:
    şifre, token/API anahtarı, IBAN, kart numarası, TC kimlik numarası, ham OCR
    veya base64 fiş verisi hafızaya alınmaz. Parent, child hafızasına yalnızca
    family-switch ile aktif profil child olduğunda yazabilir; prompt'tan gelen
    `user_id` kullanılmaz.
27. **Final demo polish yüzeyleri:** Ana uygulama kabuğunda breadcrumb ve ayrı
    `Zarflar` navigasyon linki vardır; zarf linki mevcut `/goals?sekme=zarflar`
    yüzeyini kullanır ve eski dashboard linkleri `next.config.ts` redirect'leriyle
    korunur. Dashboard boş durum/onboarding turu, context-aware insight aksiyonları,
    5 sn geri almalı insight kapatma, aylık özet paylaşım kartı, ay sonu
    projeksiyon bandı ve yaklaşık benchmark kartı gösterir. Aile sayfası parent-only
    finans özetini üye bazlı kategori kırılımıyla genişletir. Çocuk lite modda
    kalıcı rozet şeridi gösterilebilir. Finans Okulu'nda haftalık mini quiz widget'ı
    eğitim amaçlıdır ve yatırım/ürün tavsiyesi vermez. Bildirim merkezi okundu
    durumu ve geri almalı kapatma kullanır. Hesap sayfasındaki haftalık e-posta
    özeti toggle'ı demo/mock tercihtir; gerçek e-posta göndermez ve yalnızca
    tarayıcı localStorage'ına kaydedilir.
28. **Aylık Koç Raporu (DOCX + grafik + güvenli AI illüstrasyon):** Kullanıcı
    sohbetten kişisel veya parent ise aile kapsamlı aylık rapor isteyebilir.
    Agent `generate_monthly_report` aracıyla aktif profil state'inden gelen
    `user_id` kapsamını kullanır; prompt'tan kullanıcı/kapsam değiştirme kabul
    edilmez. Çıktı MVP'de yalnızca DOCX'tir ve private MinIO `reports` bucket'ına
    yazılır; indirme `GET /api/reports/{id}/download` ile auth + rapor sahibi
    kontrolünden geçer. Rapor gelir/gider, kategori kırılımı, geçen ay
    karşılaştırması, zarf/hedef/tasarruf durumu, abonelik etkisi, parent-only aile
    üye kırılımı, grafik PNG'leri ve genel koç değerlendirmesi içerir. Güvenli AI
    illüstrasyonları anlatımı güçlendirmek için eklenebilir; görsel prompt'una
    kullanıcı adı, çocuk adı, satıcı listesi, tutar, fiş detayı, ham OCR, IBAN,
    kart veya kimlik bilgisi gönderilmez. Kişisel raporda en fazla 2, aile
    raporunda en fazla 3 AI illüstrasyon denenir; görsel servis hazır değilse
    rapor görselsiz değil, AI illüstrasyon bölümü atlanarak üretilir. Child ve
    individual kullanıcılar sadece kendi raporunu alır; parent açıkça aile/çocuk
    dahil raporu isterse aile üyeleri rapora katılır.

### 12.3 Stretch (ÖNCE 1–11 bitmeli)

29. Gelişmiş hedef otomasyonu (otomatik katkı eşleştirme, hedef kilidi)
30. Tam quiz modu ve kalıcı öğrenme ilerlemesi
31. Magic link auth (email-only login, parola yok)
32. Aylık Koç Raporu PDF renderer'ı (DOCX ile aynı rapor spec'inden üretilir)

### 12.4 Mobil uygulama (Flutter, v0.41)

**29M. Mobil parite hedefi:** `mobile/` altındaki Flutter uygulaması web
yüzeyindeki tüm kullanıcı özelliklerini taşımalıdır: kayıt/giriş + demo hesaplar,
dashboard (özet, zarflar, grafikler, insight'lar, onboarding, benchmark, ay
sonu projeksiyonu, aylık özet paylaşım kartı), işlemler (CRUD + düzenleme),
gelir/gider detay ekranı, fiş yükleme + OCR onayı, hedefler ve zarflar,
Finans Okulu (hazır + özel ders + TTS + mini quiz), aile yönetimi + profil
değiştirme (family switch), bildirim merkezi, sohbet (streaming SSE, tool
izleri, sohbet içi grafik/görsel, onay kartları, sesli koç, geçmiş), hesap
yönetimi (profil düzenleme, hafıza görüntüleyici, CSV/ZIP dışa aktarma,
hesap silme) ve çocuk lite mod (`age_status='minor'` sade tema).

**30M. Mobil mimari kurallar:**
- Mobil istemci aynı FastAPI backend'ini kullanır; yeni endpoint eklenmez,
  kapsam kuralları (İK-1..İK-18) backend'de zaten zorunlu kılındığı için
  değişmez.
- Para yine float değil, tam sayı kuruş (`int` kuruş) veya string Decimal
  gösterimiyle taşınır; format `1.250,50 ₺` (Bölüm 6).
- Tüm UI metinleri Türkçe; tarih `gg.aa.yyyy`, saat `HH:mm`.
- JWT `flutter_secure_storage`'da saklanır; aktif çocuk profili web'deki
  `active-profile` mekanizmasının mobil karşılığı olarak ayrı tutulur ve
  `POST /api/family/switch/{child_id}` token'ı ile değiştirilir.
- Sesli koç web ile aynı sağlayıcı seçimini desteklemelidir: Gemini Live
  gerçek zamanlı ses oturumu ve başarısızlıkta veya diğer sağlayıcılarda
  `POST /api/stt` → sohbet → `POST /api/tts` kaskadı. Live yolunun cihaz ve
  sağlayıcı üzerinde doğrulanması gerekir; kaskad tek başına tam parite sayılmaz. Provider STT/TTS
  hatalarında cihaz yedekleri kullanılabilir.
- Mobil tasarım web tasarım dilini (renk paleti, kart dili, Türkçe ton)
  korur ama mobil düzen uyarlarır: alt navigasyon çubuğu (BottomNavigation),
  büyük dokunma hedefleri, tek kolon kart akışı, klavye/scroll ergonomisi;
  P9 (mobile-first) ilkesi mobil tarafta hayata geçirilir.
- Web bileşeni korunur ve mevcut davranışı değişmez; mobil ekleme web'i
  kırmaz.


---

## 13. Stack

| Katman | Teknoloji | Versiyon |
|---|---|---|
| Frontend | Next.js (App Router) | 15.x |
| UI | Tailwind + shadcn/ui | latest |
| Charts | Recharts | 2.x |
| Frontend pkg manager | pnpm | latest |
| Mobil uygulama | Flutter (Dart) | 3.47.x |
| Mobil state | Riverpod (codegen yok) | 2.x |
| Mobil grafik | fl_chart | latest |
| Mobil router | go_router | latest |
| Backend | FastAPI | 0.115+ |
| Python | 3.12 | |
| Backend pkg manager | uv (lockfile commit) | latest |
| Agent | LangGraph + LangChain | 0.2+ / 0.3+ |
| LLM | Gemini doğrudan veya OpenRouter üzerinden `google/gemini-3.1-flash-lite`; OpenRouter görsel model `google/gemini-3.1-flash-image-preview` | `LLM_PROVIDER=gemini\|openrouter`, `langchain-google-genai`, `langchain-openai` |
| Database | PostgreSQL | 16 |
| ORM | SQLAlchemy 2.0 + Alembic | |
| Storage | MinIO (S3 uyumlu) | |
| Auth | FastAPI custom (email + password + JWT). NextAuth.js sadece frontend session taşıyıcı. | |
| Deploy | Coolify on Hetzner VPS | |
| Cron | Scheduler-ready Python worker + manuel refresh endpoint | Platform cron/APScheduler daha sonra bağlanabilir |

---

## 14. Mimari

```
┌────────────────────────────────────────────────┐
│ Next.js Frontend (port 3000)                    │
│  /dashboard  /transactions  /income-expense      │
│  /goals  /learn  /chat  /family  /account        │
└──────────────────┬──────────────────────────────┘
                   │ HTTPS
┌──────────────────▼──────────────────────────────┐
│ FastAPI Backend (port 8000)                     │
│  /api/auth/*  /api/transactions  /api/chat/stream│
│  /api/receipts/upload  /api/insights  /api/family│
│  /api/subscriptions                              │
└──────────┬───────────────────┬──────────────────┘
           │                   │
  ┌───────▼─────────┐   ┌─────▼──────────────┐
  │ LangGraph Agent │   │ Proactive Worker   │
  │ (in-process)    │   │ (manual/cron-ready)│
  └───────┬─────────┘   └─────┬──────────────┘
           └─────────┬─────────┘
                     │
   ┌─────────────────▼───────────────────────────┐
   │ PostgreSQL 16   │ Gemini 2.5 │ MinIO        │
   └─────────────────┴────────────┴──────────────┘
```

---

## 15. PostgreSQL şeması

> **Not (v0.3):** `password_hash` kolonu `users` tablosuna eklendi (NULL'lanabilir; child satırlarında NULL, parent/individual için NOT NULL uygulama katmanında zorlanır). Tüm tablolara `updated_at TIMESTAMPTZ DEFAULT NOW()` standart kolon eklendi (ORM tarafında `onupdate=func.now()` ile otomatik güncellenir).

```sql
-- ===== KULLANICI VE AİLE =====
CREATE TABLE users (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email           TEXT UNIQUE NOT NULL,
  name            TEXT NOT NULL,
  role            TEXT NOT NULL CHECK (role IN ('parent','child','individual')),
  parent_id       UUID REFERENCES users(id) ON DELETE CASCADE,
  family_id       UUID,
  password_hash   TEXT,  -- NULL for child accounts; NOT NULL enforced at app layer for parent/individual
  birth_date      DATE,
  finance_level   TEXT DEFAULT 'beginner'
                  CHECK (finance_level IN ('beginner','intermediate','advanced','child')),
  is_demo         BOOLEAN DEFAULT FALSE,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ===== KATEGORİ VE İŞLEMLER =====
CREATE TABLE categories (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID REFERENCES users(id) ON DELETE CASCADE,  -- NULL = sistem default kategorisi
  name            TEXT NOT NULL,
  icon            TEXT,
  parent_id       UUID REFERENCES categories(id),
  budget_monthly  NUMERIC(12,2),
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE transactions (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id           UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  amount            NUMERIC(12,2) NOT NULL,
  type              TEXT NOT NULL CHECK (type IN ('income','expense')),
  category_id       UUID REFERENCES categories(id),
  description       TEXT,
  merchant          TEXT,
  occurred_at       TIMESTAMPTZ NOT NULL,
  source            TEXT DEFAULT 'manual'
                    CHECK (source IN ('manual','receipt_ocr','recurring')),
  receipt_image_url TEXT,
  raw_ocr_data      JSONB,
  created_at        TIMESTAMPTZ DEFAULT NOW(),
  updated_at        TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_tx_user_date ON transactions(user_id, occurred_at DESC);
CREATE INDEX idx_tx_category ON transactions(category_id);
CREATE INDEX idx_tx_merchant ON transactions(merchant);

CREATE TABLE saving_goals (
  id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                 UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  goal_type               TEXT NOT NULL DEFAULT 'expense_reduction'
                          CHECK (goal_type IN ('expense_reduction','accumulation')),
  category_id             UUID REFERENCES categories(id) ON DELETE SET NULL,
  title                   TEXT NOT NULL,
  baseline_amount         NUMERIC(12,2) NOT NULL,
  target_spending_amount  NUMERIC(12,2) NOT NULL,
  target_saving_amount    NUMERIC(12,2) NOT NULL,
  target_amount           NUMERIC(12,2),       -- accumulation goals only
  current_amount          NUMERIC(12,2) NOT NULL DEFAULT 0,
  monthly_contribution    NUMERIC(12,2),
  start_date              TIMESTAMPTZ NOT NULL,
  end_date                TIMESTAMPTZ NOT NULL,
  status                  TEXT NOT NULL DEFAULT 'active'
                          CHECK (status IN ('active','completed','paused')),
  strategy                JSONB,
  created_by              TEXT NOT NULL DEFAULT 'manual'
                          CHECK (created_by IN ('manual','agent')),
  created_at              TIMESTAMPTZ DEFAULT NOW(),
  updated_at              TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_saving_goals_user_status ON saving_goals(user_id, status);
CREATE INDEX idx_saving_goals_user_type_status ON saving_goals(user_id, goal_type, status);
CREATE INDEX idx_saving_goals_category ON saving_goals(category_id);

CREATE TABLE subscriptions (
  id                          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name                        TEXT NOT NULL,
  merchant                    TEXT,
  amount                      NUMERIC(12,2) NOT NULL,
  type                        TEXT NOT NULL DEFAULT 'expense'
                              CHECK (type IN ('income','expense')),
  billing_cycle               TEXT NOT NULL
                              CHECK (billing_cycle IN ('weekly','monthly','yearly','custom')),
  recurrence_interval         INT NOT NULL DEFAULT 1 CHECK (recurrence_interval >= 1),
  recurrence_unit             TEXT NOT NULL DEFAULT 'month'
                              CHECK (recurrence_unit IN ('day','week','month','year')),
  next_billing_date           DATE,
  category_id                 UUID REFERENCES categories(id),
  is_active                   BOOLEAN DEFAULT TRUE,
  detected_from_transactions  BOOLEAN DEFAULT FALSE,
  usage_score                 NUMERIC(3,2),
  created_at                  TIMESTAMPTZ DEFAULT NOW(),
  updated_at                  TIMESTAMPTZ DEFAULT NOW()
);

-- ===== AGENT KATMANI =====
CREATE TABLE conversations (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID REFERENCES users(id) ON DELETE CASCADE,
  started_at  TIMESTAMPTZ DEFAULT NOW(),
  updated_at  TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE messages (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID REFERENCES conversations(id) ON DELETE CASCADE,
  role            TEXT NOT NULL CHECK (role IN ('user','assistant','tool')),
  content         TEXT NOT NULL,
  tool_calls      JSONB,
  tool_name       TEXT,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_msg_conv ON messages(conversation_id, created_at);

CREATE TABLE agent_memory (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  key         TEXT NOT NULL,
  value       JSONB NOT NULL,
  created_at  TIMESTAMPTZ DEFAULT NOW(),
  updated_at  TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, key)
);

CREATE TABLE proactive_insights (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  insight_type  TEXT NOT NULL,
  title         TEXT NOT NULL,
  content       TEXT NOT NULL,
  severity      TEXT DEFAULT 'info'
                CHECK (severity IN ('info','warning','critical')),
  action_label  TEXT,
  is_dismissed  BOOLEAN DEFAULT FALSE,
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  updated_at    TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX idx_insight_user ON proactive_insights(user_id, created_at DESC)
  WHERE is_dismissed=FALSE;
```

---

## 16. LangGraph agent iskeleti

```python
# backend/app/agent/graph.py
# Not (v0.7): gerçek kod LLM_PROVIDER ile doğrudan Gemini veya OpenRouter
# OpenAI-compatible endpoint seçebilir. Aşağıdaki iskelet doğrudan Gemini yolunu gösterir.
from typing import TypedDict, Annotated, Sequence
from langgraph.graph import StateGraph, END
from langgraph.graph.message import add_messages
from langgraph.prebuilt import ToolNode
from langchain_core.messages import BaseMessage, SystemMessage
from langchain_google_genai import ChatGoogleGenerativeAI
from .tools import (
    get_spending, get_subscriptions, analyze_receipt,
    explain_concept, simulate_scenario, get_user_memory,
    visualize_spending, illustrate_concept, create_custom_lesson,
    create_saving_goal, create_accumulation_goal, get_saving_goals,
    get_saving_goal_progress, visualize_saving_goals
)
from .prompts import build_system_prompt

class AgentState(TypedDict):
    messages: Annotated[Sequence[BaseMessage], add_messages]
    user_id: str
    user_role: str          # 'parent' | 'child' | 'individual'
    finance_level: str      # 'beginner' | 'intermediate' | 'advanced' | 'child'

TOOLS = [
    get_spending, get_subscriptions, analyze_receipt,
    explain_concept, simulate_scenario, get_user_memory,
    visualize_spending, illustrate_concept, create_custom_lesson,
    create_saving_goal, create_accumulation_goal, get_saving_goals,
    get_saving_goal_progress, visualize_saving_goals, create_custom_lesson,
]

llm = ChatGoogleGenerativeAI(
    model="gemini-2.5-flash",
    temperature=0.3,
).bind_tools(TOOLS)

def agent_node(state: AgentState):
    sys = build_system_prompt(
        role=state["user_role"],
        level=state["finance_level"],
    )
    response = llm.invoke([SystemMessage(content=sys)] + list(state["messages"]))
    return {"messages": [response]}

def should_continue(state: AgentState):
    last = state["messages"][-1]
    return "tools" if getattr(last, "tool_calls", None) else END

workflow = StateGraph(AgentState)
workflow.add_node("agent", agent_node)
workflow.add_node("tools", ToolNode(TOOLS))
workflow.set_entry_point("agent")
workflow.add_conditional_edges("agent", should_continue, {"tools": "tools", END: END})
workflow.add_edge("tools", "agent")

agent = workflow.compile()
```

### Tool interface'leri

```python
# backend/app/agent/tools.py
from langchain_core.tools import tool

@tool
def get_spending(user_id: str, category: str = None, days: int = 30) -> dict:
    """Kullanıcının harcama özetini döner. category boşsa tüm kategoriler."""
    ...

@tool
def get_subscriptions(user_id: str, only_active: bool = True) -> list[dict]:
    """Aktif abonelikleri ve kullanım skorlarını döner."""
    ...

@tool
def analyze_receipt(image_base64: str, user_id: str) -> dict:
    """Fiş görselinden transaction çıkarır (Gemini Vision)."""
    ...

@tool
def explain_concept(concept: str, user_level: str = "beginner") -> str:
    """Finansal kavramı seviyeye göre açıklar."""
    ...

@tool
def simulate_scenario(scenario: str, user_id: str) -> str:
    """Kullanıcı verisi üzerinde finansal senaryo simüle eder."""
    ...

@tool
def get_user_memory(user_id: str, key: str = None) -> dict:
    """Agent'in kullanıcı hakkında hatırladığı bilgileri çeker."""
    ...

@tool
def visualize_spending(
    user_id: str,
    days: int = 30,
    chart_type: str = "bar",
    category: str = None,
    target: str = None,
    targets: list[str] = None,
    target_type: str = None,
    query: str = None,
) -> dict:
    """Kapsam içi harcamadan bar/pie/monthly chart spec döner."""
    ...

@tool
def illustrate_concept(user_id: str, concept: str) -> dict:
    """Koç modunda finansal kavram için eğitim illüstrasyonu URL'i döner."""
    ...

@tool
def create_custom_lesson(
    user_id: str,
    topic: str,
    level: str = "beginner",
    duration_minutes: int = 5,
    include_examples: bool = True,
    include_quiz: bool = True,
    visual: bool = False,
) -> dict:
    """Finans Okulu için kalıcı kaydetmeden anlık, yapılandırılmış özel ders döner."""
    ...
```

### System prompt iskelet

```python
# backend/app/agent/prompts.py
def build_system_prompt(role: str, level: str) -> str:
    return f"""Sen Cüzdan Koçu'sun — Türk aileleri için finans asistanı ve koçu.

İki modda çalışırsın:
- ASISTAN: Harcama, gelir, abonelik, fiş analizi
- KOÇ: Finansal kavram açıklama, senaryo simülasyonu

Kullanıcının rolü: {role}, finansal seviyesi: {level}.

Kuralların:
1. Her zaman Türkçe yanıtla.
2. Veri gerektiren her soruda önce tool çağır.
3. Seviyeye göre dil ayarla.
4. Çocuk için: harçlık, oyuncak, dondurma örnekleri.
5. Tutar formatı: "1.250,00 ₺" (binlik nokta, ondalık virgül, sonra ₺).
6. Tarih formatı: "15.05.2026".
7. Yargılayıcı dil yasak.
8. Finansal tavsiye verme — bilgilendir, simüle et, yönlendirme.
9. İlgili önemli bir uyarı varsa cevabın sonuna ekle.
10. Önemli kullanıcı bilgisini agent_memory'ye yaz.
"""
```

---

## 17. Proaktif uyarı sistemi

`backend/app/workers/proactive.py` — manuel çalıştırılabilir, cron/platform scheduler'a bağlanmaya hazır job. MVP'de `POST /api/insights/refresh` tek kullanıcı/aile kapsamını yeniler; worker ise child dışı tüm kullanıcılar için toplu yenileme yapar.

**Kural 1 — Düşük aktivite / onboarding:**
```
son 30 günde görünür transaction yok
→ insight_type='low_activity', severity='info'
```

**Kural 2 — Aylık durum özeti:**
```
current_income, current_expense, balance = bu ay görünür transaction toplamları
→ insight_type='monthly_status', severity='warning' if balance < 0 else 'info'
```

**Kural 3 — Kategori artışı ve bütçe aşımı:**
```
current_category_total > previous_month_category_total * 1.25
→ insight_type='spending_spike', severity='warning'

current_category_total > categories.budget_monthly
→ insight_type='category_overspending', severity='critical'
```

**Kural 4 — Yaklaşan tekrarlayan kayıt:**
```
subscriptions.is_active=true
AND next_billing_date bugünden sonraki 7 gün içinde
→ insight_type='upcoming_recurring', severity='warning' if type='expense' else 'info'
```

**Kural 5 — Abonelik yükü ve fiş katkısı:**
```
total_recurring_expense_monthly > current_income * 0.10
→ insight_type='savings_opportunity', severity='info'

bu ay source='receipt_ocr' transaction varsa
→ insight_type='receipt_activity', severity='info'
```

---

## 18. 8 günlük plan

Bu plan iki full-stack kişi arasında **task bazlı** paylaşılır:

- Her task tek kişiye aittir; aynı task iki kişiye yazılmaz.
- Bir task frontend + backend + test + deploy işlerini birlikte içerebilir.
- Bağımlılık varsa bu, tek yönlü teslimdir; ortak sahiplik değildir.

| Gün | Tarih | Person A | Person B |
|---|---|---|---|
| 1 | 11 May Pzt | Repo + FastAPI + Postgres + Docker Compose + Alembic + auth iskelet | Next.js init + Tailwind + shadcn + layout + route plan + chat UI mockup |
| 2 | 12 May Sal | Task 1: Auth akışı uçtan uca | Task 2: Transaction akışı + chat mock uçtan uca |
| 3 | 13 May Çar | Task 3: Agent harcama sorgusu + stream backend | Task 4: Dashboard analytics + stream chat UI |
| 4 | 14 May Per | Task 5: Receipt ingestion backend slice | Task 6: Receipt confirmation + history UI |
| 5 | 15 May Cum | Task 7: Family management uçtan uca | Task 8: Child coach experience uçtan uca |
| 6 | 16 May Cmt | Task 9: Proactive insights + deploy | Task 10: Insight UI + mobile/dark polish |
| 7 | 17 May Paz | Task 11: Smoke test + mimari diyagram + demo script | Task 12: README + demo assets + form copy |
| 8 | 18 May Pzt | Buffer + bug fix + form hazırlığı | Buffer + form hazırlığı |
| 9 | 19 May Pzt | Form gönder (öğleden önce) + son test | Form gönder + son test |

**Her gün 21:00 senkron — 30 dk Discord, ne yapıldı / yarın ne / blocker.**

**Günlük task listesi, owner'lar ve detaylar için:** `TEAM_PROTOCOL.md`

**Task bağımlılığı, branch ve review kuralları için:** `WORKDIVISION.md`

---

## 19. Repo yapısı

```
cuzdan-kocu/
├── README.md
├── docker-compose.yml
├── .env.example
├── frontend/
│   ├── app/
│   │   ├── (auth)/login/page.tsx
│   │   ├── dashboard/page.tsx
│   │   ├── chat/page.tsx
│   │   ├── receipts/page.tsx
│   │   ├── family/page.tsx
│   │   └── api/[...]/route.ts
│   ├── components/
│   │   ├── ui/                  # shadcn
│   │   ├── ChatStream.tsx
│   │   ├── ReceiptUploader.tsx
│   │   ├── SpendingChart.tsx
│   │   ├── InsightBanner.tsx
│   │   └── FamilySwitch.tsx
│   ├── lib/api.ts
│   └── package.json
├── backend/
│   ├── app/
│   │   ├── main.py
│   │   ├── config.py
│   │   ├── db.py
│   │   ├── auth.py
│   │   ├── routers/
│   │   │   ├── auth.py
│   │   │   ├── transactions.py
│   │   │   ├── receipts.py
│   │   │   ├── chat.py
│   │   │   ├── insights.py
│   │   │   └── family.py
│   │   ├── models/
│   │   │   ├── user.py
│   │   │   ├── transaction.py
│   │   │   ├── subscription.py
│   │   │   ├── conversation.py
│   │   │   ├── memory.py
│   │   │   └── insight.py
│   │   ├── agent/
│   │   │   ├── graph.py
│   │   │   ├── tools.py
│   │   │   └── prompts.py
│   │   ├── workers/
│   │   │   └── proactive.py
│   │   ├── services/
│   │   │   ├── gemini.py
│   │   │   └── ocr.py
│   │   └── utils/
│   │       ├── tl_format.py
│   │       └── date_format.py
│   ├── alembic/
│   ├── tests/
│   ├── pyproject.toml
│   └── Dockerfile
├── seeds/
│   ├── demo_family.py
│   └── sample_receipts/
├── mobile/                          # Flutter mobil istemci (v0.40, §12.4)
│   ├── lib/
│   │   ├── main.dart
│   │   ├── app.dart
│   │   ├── core/                    # format, sse, api client, session
│   │   ├── data/                    # models (types.ts karşılığı)
│   │   └── features/                # auth, dashboard, transactions, chat, ...
│   └── pubspec.yaml
└── docs/
    ├── master_plan.md         # bu doküman
    ├── architecture.png
    └── demo_script.md
```

---

## 20. Demo senaryoları (90 saniyelik video için)

**Senaryo 1 — Fiş yükle (25 sn)**
1. Login (Yılmaz ailesi - Ayşe)
2. Receipts sekmesi, Migros fişini sürükle bırak
3. 3 sn'de parse: "Migros, 247,50 ₺, 7 ürün, kategori: Market"
4. Onayla, dashboard'a dön
5. Kategori grafiği güncel, yeni insight: "Bu ay marketteki harcaman %32 arttı"

**Senaryo 2 — Abonelik analizi (25 sn)**
1. Chat sekmesi
2. "Aboneliklerim nasıl gidiyor?"
3. Agent trace görünür: `get_subscriptions` çağrıldı
4. Cevap streaming: "Toplam 1.247 ₺ aylık. Netflix son 3 aydır kullanılmamış (skor 0.1). İptal edersen ayda 230 ₺ tasarruf."

**Senaryo 3 — Çocuğa koç modu (25 sn)**
1. Family switch'ten Elif'e (12) geç
2. UI çocuk dostu hale gelir
3. Elif yazar: "Faiz nedir?"
4. Agent `explain_concept(faiz, level=child)` çağırır
5. Cevap: "Diyelim kumbarana 100 ₺ koydun. Banka her ay 'durduğun için sağol' diye 1 ₺ ekliyor..."

**Senaryo 4 — Senaryo simülasyonu (15 sn, bonus)**
1. Mehmet yazar: "Kredi kartının asgarisini ödesem ne olur?"
2. Agent `simulate_scenario` + `get_user_memory` çağırır
3. Cevap: "Şu anki 8.400 ₺ bakiyenle, %3.66 aylık faizle, 18 ay sonra 4.700 ₺ ekstra faiz ödersin..."

---

## 21. Puanlama haritası (100 puan)

| Kategori | Puan | Nereden |
|---|---|---|
| Kullanıcı Değeri | 20 | Türk aileleri + family modu + canlı URL |
| Teknik Puan | 20 | LangGraph + Gemini Vision + Postgres + Cron + Coolify CD |
| Performans ve Doğruluk | 10 | Demo'da gerçek fiş 5 sn'de doğru parse + Türkçe kalite |
| Agentic Yapılar | 10 | State machine + 6 tool + memory + canlı trace |
| Yenilikçilik | 10 | Proaktif insight + aile/çocuk modu + Türkçe koç |
| Kullanıcı Dostu | 10 | Canlı URL + mobile + dark + zero onboarding |
| Takım Çalışması | 10 | Dengeli task paylaşımı + tek sahipli görevler + temiz handoff |
| Sunum | 10 | (Sadece ilk 10'a kalırsak) — şu an için README + demo video kalitesi |

---

## 22. Riskler ve Plan B

| Risk | Olasılık | Etki | Plan B |
|---|---|---|---|
| Gemini Vision Türk fişinde başarısız | Orta | Yüksek | 5 demo fişi önceden parse edilmiş JSON yedek, "demo modu" toggle |
| LangGraph 1 günü aşar | Düşük | Orta | Custom while-loop tool calling yedek |
| Coolify deploy gün 6'da sorun | Düşük | Kritik | Vercel + Railway yedek; localhost demo video |
| Türkiye IP Gemini API limit | Düşük | Yüksek | `LLM_PROVIDER=openrouter` ile OpenRouter yedeği |
| Demo veri seed çalışmaz | Orta | Orta | Manuel script + JSON fixture |
| Takım üyesi hasta | Düşük | Yüksek | Full-stack ikisi de, GitHub commit + günlük senkron |
| Form son dakika sorun | Düşük | Kritik | Form 18 Mayıs öğleden sonra gönderilecek |

---

## 23. Submission checklist

Form doldurulmadan önce hazır olmalı:

- [ ] Canlı çalışan URL (Coolify'da, Türkiye'den açılır)
- [ ] Public GitHub repo (MIT lisans)
- [ ] README: banner + 30 sn GIF + tech stack + canlı URL + kurulum + demo aile bilgisi
- [ ] Demo video (60-120 sn, ekran kaydı + Türkçe voice-over)
- [ ] Mimari diyagramı PNG
- [ ] Master plan dosyası `/docs/master_plan.md`
- [ ] Demo Yılmaz ailesi credentials: `ayse@demo.cuzdan-kocu.app` / `demo123`
- [ ] Form alanları için hazır içerik (proje adı, kısa açıklama, uzun açıklama, ekip)

---

## 24. README için sunum vurguları

GitHub README'de jüri görür:

1. Banner görsel + tagline ("Türk aileleri için proaktif finans koçu")
2. 30 saniyelik animasyonlu GIF demo
3. "7 günde 2 öğrenci tarafından inşa edildi" rozeti
4. Tech stack rozetleri
5. **Canlı URL** ve test hesabı
6. Mimari diyagram
7. 4 ana özelliğin gif'leri (fiş, chat, insight, family)
8. Kurulum: `docker-compose up`
9. Mimari notlar (bu dokümana link)
10. Lisans: MIT

---

## 25. Sunum yapısı (sadece ilk 10'a kalırsak — 7 dk)

| Sn | Bölüm | Sahip | İçerik |
|---|---|---|---|
| 0–30 | Problem | Person B | 3 stat: aileler + okuryazarlık + çocuk |
| 30–90 | Çözüm | Person B | 1 cümle tanım + 3 ekran |
| 90–270 | Canlı demo | Person B | 3 senaryo: fiş → abonelik → çocuğa koç |
| 270–360 | Mimari | Person A | Diyagram + LangGraph state machine |
| 360–390 | Agentic vurgu | Person A | Canlı agent trace |
| 390–420 | Yenilikçilik + kapanış | Person B | Proaktif + aile + Türkçe + canlı URL |

İlk 10 açıklandıktan sonra detayları yazılacak.

---

## 26. Doğrulanması gereken varsayımlar

Bu maddeler Faruk + takım arkadaşı tarafından onaylanmalı; aksi halde değişir:

1. Parent ailesinin tüm verilerini görür, child sadece kendi verisini görür.
2. Hesap kaydı email + password (bcrypt veya argon2id) ile. JWT 7 gün, refresh yok. SMS yok, sosyal login yok. Magic link Bölüm 12.3 stretch'e alındı.
3. Aboneliğin "kullanım skoru" basitçe son 90 gün transaction varlığıyla hesaplanır; banka API entegrasyonu yok.
4. Çocuk hesabını parent yaratır, child kendi kayıt olamaz.
5. Lisans MIT, GitHub repo public.
6. Demo video çekiminde gerçek bir Türk fişi (sahte amount'lar) kullanılacak.
7. İlk versiyon tek banka entegrasyonu yok; tüm veri manuel veya OCR.
8. KVKK detayı için yalnızca disclaimer, gerçek uyum süreci hackathon dışı.

---

## 27. Coding agent için talimat (TL;DR)

Coding agent (Claude Code/Cursor/Aider) ile çalışırken:

1. Her yeni feature başlamadan önce ilgili user story (US-1..US-10) ve iş kuralları (İK-1..İK-18) kontrol et.
2. Veri yazan her endpoint'te `user_id` filtresi olmalı (İK-4, İK-5).
3. Tutar = `NUMERIC(12,2)`, tarih = `TIMESTAMPTZ` (İK-2, İK-3).
4. Türkçe metin, TL formatı, Türk tarih (Bölüm 6).
5. Agent tool çağrılarında `user_id` LLM'den değil state'ten alınır (İK-7).
6. Yeni özellik scope dışıysa Bölüm 12.3 stretch'e ekle, doğrudan kodlama.
7. Tasarım prensiplerine aykırı bir karar varsa kodlamaya başlamadan dokümanı güncelle.
8. Şifreler bcrypt/argon2 (Bölüm 10), API anahtarları log'a düşmez (İK-15).
9. Demo veri `is_demo=true` ile işaretli (İK-13).
10. Son commit'ten önce kontrol: tüm UI metinleri Türkçe mi? Tüm tutarlar `₺` ile mi? Tüm tarihler `gg.aa.yyyy` mi?
11. Her tabloda `created_at` + `updated_at` ikilisi var. SQLAlchemy model: `Mapped[datetime] = mapped_column(server_default=func.now(), onupdate=func.now())`.

---

**Doküman versiyonu:** 0.41
**Son güncelleme:** 13 Kasım 2026
**v0.41 değişiklikleri:** Mobil parite hedefi doğrulanmış sonuç yerine hedef
olarak düzeltildi; Gemini Live da web ile eşit kapsamda zorunludur.
**v0.40 değişiklikleri:** `mobile/` altına Flutter mobil istemcisi eklendi
(§12.4): web özellik paritesi, mobil mimari kuralları, sesli koç kaskad
modu ve çocuk lite mod karşılıkları tanımlandı. Web bileşeni değişmez.
**v0.39 değişiklikleri:** OpenRouter sesli sohbet yolu tek turluk buton davranışından
kalıcı oturum paneline genişletildi. Panel açıkken frontend konuşma/sessizlik
algısıyla kullanıcı turunu otomatik kaydeder, bırakınca gönderir, yanıtı TTS ile
okutur ve oturum kapanana kadar yeniden dinlemeye döner.
**v0.38 değişiklikleri:** `/chat` için ayrı sesli sohbet modu eklendi. Doğrudan
Gemini yolunda `gemini-3.1-flash-live-preview` Live API oturumu kısa ömürlü
ephemeral token ile açılır ve cevap üretimini mevcut scoped agent/tool akışına
delege eder; OpenRouter yolunda aynı deneyim STT → chat/LLM → TTS zinciriyle
kurulur. Sesli turlar normal konuşma geçmişine yazılır; Gemini Live başlatılamazsa
provider-backed non-realtime yoluna geri düşer.
**v0.37 değişiklikleri:** Direct Gemini STT yolu tarayıcıdan gelen desteklenmeyen ses
kapsayıcılarını backend'de WAV'a normalize eder; OpenRouter `google/chirp-3` yolu
desteklediği tarayıcı formatlarını doğrudan almaya devam eder.
**v0.36 değişiklikleri:** Sesli koç kapsamı provider-backed speech-to-text ile
genişletildi: `/api/stt` direct Gemini audio understanding veya OpenRouter
`google/chirp-3` üzerinden kayıtlı sesi metne çevirir; provider hatalarında
browser `SpeechRecognition` yedek akışı kullanılır. TTS provider hatalarında
browser `speechSynthesis` yedeği devreye girer ve aynı mesajın ses blob'u tekrar
kullanılır.
**v0.35 değişiklikleri:** Sesli koç kapsamı tarayıcı TTS'den provider-backed TTS'ye
çıkarıldı: `/api/tts` auth'lu backend yüzeyi eklendi; doğrudan Gemini yolunda
`gemini-3.1-flash-tts-preview`, OpenRouter yolunda
`google/gemini-3.1-flash-tts-preview` kullanılır. Web Speech mikrofon girişi korunur;
gerçek zamanlı görüşme hâlâ kapsam dışıdır.
**v0.34 değişiklikleri:** Aylık Koç Raporu core demo kapsamına eklendi: sohbetten
DOCX rapor üretimi, grafik PNG'leri, güvenli AI illüstrasyonları, parent-only aile
kapsamı ve private auth kontrollü indirme. PDF üretimi stretch kapsamına alındı.
**v0.33 değişiklikleri:** Zarf silme davranışı kullanıcı beklentisiyle hizalandı:
silme artık zarfı `0,00 ₺` kapalı limit olarak listede bırakmaz; aktif profil için
kategori-backed zarf kaydı kaldırılır. Mevcut gelir/gider kayıtları silinmez;
gerekirse kategori referansları boşaltılır. Hazır/system default kategoriler doğrudan
mutasyona uğratılmaz.
**v0.32 değişiklikleri:** Route ve abonelik geçmişi metni mevcut implementasyonla
hizalandı: canlı detay yüzeyleri `/transactions`, `/income-expense` ve `/goals`
altındadır; eski `/dashboard/...` linkleri yalnızca redirect olarak korunur.
Tekrarlayan ödeme geçmişi artık `transactions.subscription_id` ile kesin eşlenir;
heuristic eşleşme yalnızca ilişkisiz eski/manuel satırlar için sunumsal fallback'tir.
**v0.31 değişiklikleri:** Final demo polish kapsamı §12.2'ye eklendi: breadcrumb,
zarf navigasyonu, onboarding/boş durum, insight geri alma/okundu, aylık özet
paylaşım kartı, aile kategori kırılımı, çocuk rozetleri, ay sonu projeksiyon bandı,
yaklaşık benchmark, haftalık quiz widget'ı, sesli koç keşif ipucu ve mock haftalık
e-posta özeti. Bu yüzeyler mevcut scoped endpoint'leri kullanır; yeni tablo, gerçek
e-posta gönderimi veya yatırım tavsiyesi yoktur.
**v0.30 değişiklikleri:** Tekrarlayan kayıt modeli düzenli gelirleri de kapsayacak
şekilde genişletildi. `subscriptions.type` gelir/gider yönünü belirler; materializer
aynı idempotency kuralıyla `transactions.source='recurring'` kaydını gelir veya
gider olarak yazar. Maaş, kira geliri ve faiz geliri düzenli gelir; abonelik/fatura
düzenli gider olarak modellenir.
**v0.29 değişiklikleri:** Paralel Day 7 branchleri tek kapsamda birleştirildi:
veri değiştiren hedef/zarf agent araçları için sohbet onayı, yerelleştirilmiş tool
argümanı ayrıştırma, Web Speech sesli koç MVP'si, bildirim merkezi, idempotent
insight yenileme ve açık onaylı güvenli `agent_memory` yazımı birlikte core demo
kapsamındadır. Yeni tablo eklenmedi; zarf bütçesi kategori-backed modelde, hafıza
yazımı aktif profil ve hassas veri korumalarıyla kalır.
**v0.28 değişiklikleri:** Agent'ın hedef/zarf/akıllı plan gibi veri değiştiren
araçları sohbet içinde açık kullanıcı onayı olmadan çalışmaz. Backend önce
`approval_required` SSE event'i gönderir, frontend onay kartı gösterir; kullanıcı
onaylarsa aynı konuşmaya `approval_id` + `approval_decision` ile dönülür ve araç
ancak o zaman çalışır. Canlı LLM yolunda model veri değiştiren tool call üretebilir,
ama backend bu çağrıyı ToolNode çalışmadan yakalayıp onay kartına çevirir. Okuma,
listeleme ve görselleştirme araçları onay gerektirmez.
**v0.27 değişiklikleri:** Agent zarf oluşturma sözleşmesi UI ile hizalandı:
`create_envelope_budget` artık slug değil kullanıcıdan gelen zarf adını alır; hazır
adlar mevcut zarfa, farklı adlar özel kategori-backed zarfa yazılır. Güncelleme ve
silme için agent önce `get_envelopes` ile slug doğrular.
**v0.26 değişiklikleri:** Zarf oluşturma kapsamı netleştirildi: hazır zarflara ek
olarak kullanıcı özel zarf açabilir, fakat yeni tablo yoktur; özel zarflar aktif
kullanıcının kategori kaydı ve pozitif `budget_monthly` değeriyle temsil edilir.
**v0.25 değişiklikleri:** Zarf ve akıllı hedef agent yönetim kapsamı netleştirildi:
agent hedefleri ve zarfları listeleyebilir, oluşturabilir, güncelleyebilir ve
silebilir. Not: v0.33 zarf silme davranışını güncelledi; aktif profil için zarf
satırı listeden kaldırılır, gelir/gider kayıtları silinmez.
**v0.24 değişiklikleri:** Finans Okulu kapsamı anlık özel ders üretimini içerecek
şekilde genişletildi. `create_custom_lesson` agent aracıdır; konu/seviye/süre/
örnek/quiz/görsel tercihleriyle yapılandırılmış ders taslağı üretir, kalıcı ders
tablosu eklemez ve yatırım tavsiyesi yasağını değiştirmez.
**v0.23 değişiklikleri:** Akıllı hedef yönetimi kapsamı netleştirildi:
kullanıcı scoped hedefleri duraklatabilir, yeniden aktif edebilir, tamamlandı
işaretleyebilir, silebilir ve aktif birikim hedeflerine manuel katkı ekleyebilir. Katkı ekleme işlem defterine
otomatik transaction yazmaz; `Koçtan plan iste` mevcut chat handoff mekanizmasını
kullanır.
**v0.22 değişiklikleri:** Akıllı hedeflerde sohbetten mevcut hedefleri listeleme
ve grafikle gösterme kapsamı netleştirildi. Agent araç setine `get_saving_goals`
ve `visualize_saving_goals` eklendi; `/dashboard/goals` hedef kartları tıklanabilir
detay/ilerleme/taktik yüzeyine dönüştü.
**v0.21 değişiklikleri:** §12.2'de `Akıllı hedefler` kapsamı tasarruf ve
birikim hedeflerini tek MVP yüzeyinde birleştirdi. `saving_goals` mevcut tablo
ailesi `goal_type='expense_reduction'|'accumulation'`, `target_amount`,
`current_amount` ve `monthly_contribution` alanlarıyla iki hedef türünü de
taşıyabilir; `create_accumulation_goal` agent aracı eklendi. Stretch maddesi
otomatik katkı eşleştirme gibi gelişmiş hedef otomasyonuna daraltıldı.
**v0.20 değişiklikleri:** `day-1-bootstrap` ve `semih/zarf-budget-goals`
branchlerindeki paralel Day 7 scope kararları tek planda birleştirildi.
§12.2 yeniden numaralandırıldı; gelir/gider detayları, tekrarlayan ödeme
materializer'ı, zarf bütçesi, kategori tasarruf hedefleri, akıllı hedef planı
ve Finans Okulu birlikte core demo kapsamındadır. Scope çıkarılmadı.
**v0.19 değişiklikleri:** §12.2'ye Finans Okulu eklendi. Hazır ve kontrollü
ders başlıkları mevcut chat/concept araçlarıyla açıklanır, istenirse görselle
anlatılır ve tarayıcı TTS ile sesli okutulur. Video generation, gerçek zamanlı
sesli görüşme ve yatırım tavsiyesi kapsam dışı kalır.
**v0.18 değişiklikleri:** Paralel branchlerde iki ek kapsam oluştu:
`visualize_spending` kategori ve abonelik/satıcı eşleşmeleri için aylık trend
(`monthly`) grafik spec'i dönebilir; ayrıca Akıllı Hedef Planı amaç odaklı
mesajlarda harcama/abonelik verisine bakıp mevcut kategori tasarruf
hedeflerinden 1–2 tane oluşturur. Video generation, gerçek zamanlı sesli
görüşme ve yatırım ürünü tavsiyesi kapsam dışı kalır.
**v0.17 değişiklikleri:** Paralel branchlerde İK-18/tekrarlayan ödeme
materializer'ı ve kategori bazlı tasarruf hedefleri eklendi. Aktif
abonelik/faturalar günü geldiğinde gider işlemine materialize edilir; kategori
hedefleri klasik birikim hedefi değil, belirli bir gider kategorisinde ay ay
azaltma hedefidir.
**v0.16 değişiklikleri:** Paralel branchlerde ayrı gelir/gider detay sayfası
ve zarf bütçesi eklendi. `/dashboard/income-expense` mevcut scoped
transaction/subscription endpoint'lerini kullanır; zarf bütçesi yeni tablo
eklemeden `categories.budget_monthly` alanını `Market`, `Fatura`, `Okul`,
`Ulaşım`, `Harçlık` ve `Birikim` zarfları için yorumlar.
**v0.15 değişiklikleri:** Sohbet geçmişi kapsamı genişletildi: kullanıcı kendi
sohbetini silebilir (`DELETE /api/conversations/{id}`), geçmiş sohbeti `/chat`
içinde sürdürebilir ve geçmiş tool ekleri (grafik/görsel) tekrar render edilir.
Veri kapsamı `Conversation.user_id == current_user.id` olarak kalır; yeni
migration yoktur.
**v0.14 değişiklikleri:** OpenRouter varsayılan modelleri güncellendi:
sohbet için `google/gemini-3.1-flash-lite`, koç görsel anlatımı için
`google/gemini-3.1-flash-image-preview`. Görsel anlatım OpenRouter modunda
`OPENROUTER_IMAGE_MODEL` ile, doğrudan Gemini modunda `GEMINI_IMAGE_MODEL` ile
seçilir; güvenlik/scope kuralları değişmedi.
**v0.13 değişiklikleri:** §16 LangGraph iskeleti v0.12 scope ile hizalandı:
`visualize_spending` ve `illustrate_concept` araçları import, `TOOLS` listesi ve
tool interface örneklerine eklendi. Kapsam/sözleşme değişmedi; v0.12'de eklenen
sohbet içi grafik ve koç görsel anlatım kararları netleştirildi.
**v0.12 değişiklikleri:** §12.2'ye 14–17 maddeleri eklendi: sohbet içi grafik
(chart tool), sohbet geçmişi sayfası, agent memory görüntüleyici ve koç görsel
anlatım (image generation) aracı. Image generation P7/A-4'ü ihlal etmemek için
sadece kavram açıklama akışına bağlandı; kullanıcı başına günlük 10 görsel
sınırı, sonuç MinIO'da `is_demo=false` bucket'ta saklanır. Yeni SSE event tipi
`image`, chart için ise tool_result.result.chart şeması frontend tarafından
algılanır. İK-4..İK-8 ve İK-15 değişmedi.
**v0.11 değişiklikleri:** §12.2'ye 13. madde olarak "Çocuk lite mod (UI)" eklendi.
`age_status='minor'` olan aktif kullanıcıda (kendisi giriş yapmış olsa da, ebeveynin
family-switch ile geçtiği çocuk profili olsa da) arayüz otomatik olarak çocuk dostu
sade moda geçer. Yeni route, endpoint veya veri kolonu eklenmedi; tema, sidebar
etiketleri, panel/sohbet/fiş ekranı sadeleştirildi. P5 (çocuk dilinde somut örnek)
ilkesi UI katmanına taşındı. Backend kapsamı (İK-4..İK-8) değişmedi.
**v0.10 değişiklikleri:** Aile modelinde ilişki rolü (`role`) ile yaş statüsü (`age_status`)
ayrıldı; manuel `age` yerine `birth_date` tek kaynak oldu. `family_id` ile iki parent +
birden çok child aynı aile kapsamına alınır. Tekrarlayan kayıtlar `custom` seçenekle her X
gün/hafta/ay/yıl destekler.
**v0.9 değişiklikleri:** Day 7 ürün polish kapsamı eklendi: işlem ve tekrarlayan ödeme
girişi tek `İşlemler` ekranında birleşir; kullanıcı hesap bilgilerini düzenleyebilir;
ebeveynler parent-only aile finans özetini görebilir; geniş ekran için sol menü
daraltılabilir. Bu ekler mevcut aile/veri kapsamı kurallarını değiştirmez.
**v0.8 değişiklikleri:** Proaktif insight kapsamı mevcut implementasyona göre güncellendi: manuel refresh endpoint'i, scheduler-ready worker, `low_activity`, `monthly_status`, `spending_spike`, `category_overspending`, `upcoming_recurring`, `savings_opportunity`, `receipt_activity` tipleri ve cron/APScheduler bağlama notu eklendi.
**v0.7 değişiklikleri:** LLM sağlayıcı seçimi eklendi: doğrudan Gemini varsayılan kalır, OpenRouter `LLM_PROVIDER=openrouter` ile yedek yol olarak desteklenir; §10 gizlilik ifadesi sağlayıcı bağımsız hale getirildi, §13 stack satırı ve §22 risk planı güncellendi.
**Sonraki güncelleme:** Handoff/ownership planı değişirse ya da yeni varsayım onayı geldiğinde.
