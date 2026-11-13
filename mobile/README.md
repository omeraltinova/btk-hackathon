# Cüzdan Koçu — Mobil (Flutter)

Flutter client for the existing Cüzdan Koçu FastAPI backend. The web app
(`frontend/`) stays untouched; this app targets the same REST + SSE API
surface so every web feature works on mobile.

## Run

```bash
cd mobile
flutter pub get
# iOS simulator / macOS — backend on localhost:8000
flutter run

# Android emulator — localhost of the host is 10.0.2.2
flutter run --dart-define=API_URL=http://10.0.2.2:8000

# Physical device — use the host's LAN IP
flutter run --dart-define=API_URL=http://192.168.1.10:8000
```

`API_URL` defaults to `http://localhost:8000` (`AppState.defaultApiBaseUrl`).

## Checks

```bash
flutter analyze   # clean
flutter test      # format + model contract tests
```

## Architecture

- `lib/state/app_state.dart` — session, active child profile, kid mode,
  theme. Mirrors the web's NextAuth + `active-profile.ts` + `kid-mode.tsx`.
- `lib/core/api/api_client.dart` — bearer-auth REST client, multipart
  upload (receipt/STT), binary download (export/TTS), and the
  `/api/chat/stream` SSE parser.
- `lib/core/storage/session_store.dart` — persisted session + active
  profile keys, same shape as the web's local/session storage.
- `lib/core/format/tl_format.dart` — `1.250,50 ₺` and `gg.aa.yyyy`
  (Europe/Istanbul); money stays decimal-string/kuruş, never float (İK-2/3).
- `lib/models/models.dart` — port of `frontend/lib/types.ts`.
- `lib/core/theme/` + `lib/core/widgets/` — ledger palette (adult
  light/dark + kid light/dark), `LedgerCard`, `ReceiptTape`, `CashEnvelope`,
  `StampLabel`, charts — the mobile counterpart of `globals.css` tokens.
- `lib/screens/` — Panel, İşlemler, Hedefler/Zarflar, Koç (chat + SSE,
  tool traces, charts, images, approval cards, STT/TTS), geçmiş, Gelir/Gider,
  Dersler, Aile, Hesap, Bellek.

## Parity notes

- Approvals resubmit to `/api/chat/stream` with `approval_id` +
  `approval_decision`, same as the web `ChatStreamRequest`.
- Family management calls pass `useActiveProfile: false`; everything else
  uses the active child token when a parent has switched profiles.
- Kid mode is derived from `age_status == 'minor'` — same trigger as the
  web `KidModeProvider` — and swaps nav labels + palette.
- Voice: mic → `POST /api/stt` (field `audio`); speaker → `POST /api/tts`
  (JSON `{text}` → WAV) played via `just_audio`.
