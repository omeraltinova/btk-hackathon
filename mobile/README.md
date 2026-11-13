# Cüzdan Koçu — Flutter Mobile App

Native mobile client for **Cüzdan Koçu**, the proactive AI finance coach for
Turkish families. It talks to the same FastAPI backend as the web app
(`../backend`) and ports **every web feature** with a mobile-adapted layout.

> The web app (`../frontend`) is untouched and keeps working. This directory
> only *adds* the mobile client.

## Run

```bash
# 1. Start the backend (from the repo root, see ../SETUP.md)
# 2. Point the app at it and run:
cd mobile
flutter pub get
flutter run --dart-define=API_URL=http://<your-machine-lan-ip>:8000
```

`API_URL` defaults to `http://localhost:8000`, which works on iOS simulators.
Android emulators need `http://10.0.2.2:8000`; physical devices need your
machine's LAN IP. Demo accounts are listed on the login screen, same as web.

## Checks

```bash
cd mobile
flutter analyze        # must report "No issues found!"
flutter test           # formatter unit tests (Turkish money/date rules)
```

## What was ported (web → mobile)

| Web route | Mobile location | Notes |
|---|---|---|
| `/login`, `/register` | Login, Register screens | Demo-account picker included |
| `/dashboard` | Panel tab | Hero, insight banner, stats, share card, trends, donut, benchmarks, goal rail, envelope preview, onboarding tour |
| `/transactions` | İşlemler tab | One-time / recurring / receipt tabs; edit + delete; subscription management |
| `/income-expense` | Menü → Gelir/Gider | Range picker, month table, pie, subscription analysis |
| `/goals` | Hedefler tab | Hedefler / Zarflar tabs; contributions, pause/resume/complete, tactics, envelope CRUD |
| `/learn` | Menü → Dersler | 17 lessons, custom lesson builder, weekly quiz (rotating, persisted) |
| `/chat` | Sohbet tab | SSE streaming, tool trace, approval cards, charts, concept images, report download, receipt attach, one-shot STT, TTS per message, cascade voice chat, auto-read |
| `/chat/history` | Sohbet → history icon | Thread list, thread view, resume, delete |
| `/family` | Menü → Aile | Overview, per-member details, add/edit/delete child, profile switch |
| `/account` | Menü → Hesap | Profile edit, password change, ZIP export, delete account |
| `/account/memory` | Hesap → Koçun hafızası | View + delete memory entries |
| Sidebar bell | App-bar bell (all screens) | Unseen badge, deep-links, swipe-to-dismiss |

## Mobile adaptations

- **Bottom navigation** (5 tabs) replaces the sidebar; secondary destinations
  live under Menü. Kid mode renames tabs (Cüzdanım, Hareketler, Hedefim, Koç,
  Menüm) and hides Gelir/Gider + Aile, like the web.
- **Bottom sheets** replace desktop dialogs for subscriptions, goals, insights.
- **Thumb-first chat composer**: receipt attach, mic, voice chat, send.
- **Kid theme**: purple/peach palette, larger radii, badge shelf, auto-read on.
- **Same Turkish rules**: `1.250,50 ₺`, `gg.aa.yyyy` (Europe/Istanbul),
  Turkish strings everywhere, money as decimal strings (never float).
- **Same security model**: 7-day JWT in secure storage, profile switching via
  `/api/family/switch`, parent-only calls use the parent token, 401 → login.

## Known gaps vs web

- **Realtime voice** (`POST /api/voice/session` → Gemini Live WebSocket) is
  replaced by the cascade voice chat (record → STT → stream → TTS loop with
  silence detection, mic pause, stop). The Live bidi-audio protocol needs a
  dedicated native audio pipeline; the cascade covers the same user journeys.
- Browser-only affordances (clipboard copy, `navigator.share`) map to the
  platform share sheet; ZIP/report/TTS bytes go through temp files.

## Structure

```
mobile/
  lib/
    main.dart            # app root, tr locale, auth gate
    core/                # api_client, api_service, auth_store, app_state,
                         # models, formatters, theme, content, category_groups
    screens/             # 13 screens (login → memory)
    widgets/             # ledger card, stamp label, receipt uploader, …
  test/                  # formatter unit tests
  android/ ios/          # platform shells (camera/mic permissions set)
```
