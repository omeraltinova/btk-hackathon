# Cüzdan Koçu — Flutter Mobile App (branch mobile-muse-ember)

Native mobile client for **Cüzdan Koçu**, the proactive AI finance coach for Turkish families.
It talks to the same FastAPI backend as the web app (`../backend`) and ports **every web feature**
with a mobile-adapted ledger design.

> The web app (`../frontend`) is untouched and keeps working. This branch only *adds* `mobile/`.

## Run

```bash
# 1. Start the backend (from the repo root, see ../SETUP.md)
# 2. Point the app at it and run:
cd mobile
flutter pub get
flutter run --dart-define=API_URL=http://<your-machine-lan-ip>:8000
```

`API_URL` defaults to `http://localhost:8000`, which works on iOS simulators.
Android emulators need `http://10.0.2.2:8000`; physical devices need your machine's LAN IP.
Demo accounts are listed on the login screen, same as web (6 accounts, password `demo123`).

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
| `/dashboard` | Panel tab | Hero, insight banner, stats, donut, goals, envelopes, tour |
| `/transactions` | İşlemler tab (Tek seferlik / Tekrarlayan / Fiş) | Edit + delete; subscription CRUD; receipt confirm |
| `/income-expense` | Menü → Gelir/Gider | Range picker, month table, pie, subscription analysis |
| `/goals` | Hedefler tab (Hedefler / Zarflar) | Contributions, pause/resume/complete, tactics, envelope CRUD |
| `/learn` | Öğren tab | 17 lessons, custom lesson handoff, weekly quiz |
| `/chat` | Sohbet tab | SSE streaming, tool trace, approval cards, charts, concept images, report download, receipt attach, one-shot STT, TTS per message |
| `/chat/history` | Sohbet → history icon | Thread list, thread view, resume, delete |
| `/family` | Menü → Aile | Overview, add/edit/delete child, profile switch (parent-only) |
| `/account` | Menü → Hesap | Profile edit, password change, ZIP export, delete account |
| `/account/memory` | Hesap → Koçun hafızası | View + delete memory entries |
| Sidebar bell | App-bar bell (all screens) | Unseen badge, deep-links, dismiss |

Navigation is 5-tab M3 bottom bar (adult: Panel/İşlemler/Hedefler/Öğren/Sohbet;
kid: Cüzdanım/Hareketler/Hedefim/Öğren/Koç). Aile/Hesap/Gelir-Gider live in the AppBar menu.
Kid lite mode triggers on `age_status == 'minor'` only (not `role`), like web.

## Mobile adaptations

- **Bottom navigation** replaces the sidebar; secondary destinations live under the AppBar menu.
- **Bottom sheets** replace desktop dialogs (radius 28 top, drag handle, SafeArea, 90% max height).
- **Thumb-first composer**: receipt attach, mic, voice chat, send (48dp targets, ListTile 56–64).
- **Kid theme**: violet/peach palette, larger radii, badge shelf, auto-read on.
- **Same Turkish rules**: `1.250,50 ₺`, `gg.aa.yyyy` (Europe/Istanbul), Turkish strings everywhere,
  money as decimal strings (never float), `user_id` from token/state never prompt (İK-7).
- **Same security model**: 7-day JWT in secure storage, profile switching via `/api/family/switch`,
  parent-only calls use the parent token, 401 → login. No secrets/IBAN in logs.

## Known gaps vs web

- **Realtime voice** (`POST /api/voice/session` → Gemini Live WebSocket) is represented as a
  cascade: one-shot STT (`record` → `/api/stt`), SSE chat/stream, TTS (`/api/tts` → WAV → `audioplayers`)
  with per-message playback and recording playback. The Live bidi-audio protocol needs a
  dedicated native audio pipeline; the cascade covers the same user journeys. `voiceSession()`
  exists in `ApiService` for parity but the Live WebSocket client is not yet wired.
- **Browser-only affordances** (clipboard copy, `navigator.share`) map to the platform share sheet;
  ZIP/report/TTS bytes go through temp files. DOCX report is downloaded + shared, not previewed in-app.
- **5s undo dismissal** and month-end projection band from polish spec are simplified to instant
  dismiss + next-month estimate text on the income/expense screen.

## Design port

4 ThemeData (adult/kid × light/dark) from OKLCH tokens in `frontend/app/globals.css` via
OKLCH→sRGB hex conversion. Ledger primitives (`LedgerSheet`, `ReceiptTape`, `EnvelopeCard`,
`StampChip`, `ActiveBadge`, hard shadows) are CustomPainter/CustomClipper widgets honoring
`prefers-reduced-motion` via `MediaQuery.disableAnimations`.

## Structure

```
mobile/
  lib/
    main.dart            # app root, tr locale, auth gate, kid themes
    core/                # api_client (SSE), api_service (49 endpoints), auth_store,
                         # app_state, models, formatters, theme, content
    screens/             # 13 screens (login → memory)
    widgets/             # ledger primitives, common views, receipt uploader
  test/                  # formatter unit tests
  android/ ios/          # platform shells (camera/mic permissions set)
```
