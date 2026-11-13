# Cüzdan Koçu — Flutter mobile client

Native client for the Cüzdan Koçu backend (FastAPI). It mirrors every feature of the
Next.js web app in `../frontend` and talks to the same `/api` contract. The web app and the
backend are untouched by this client. Scope and rules: `../docs/master_plan.md` (v0.40+).

- Flutter 3.47 stable, Dart 3.13, Riverpod 3 (`Notifier` providers), go_router 18.
- All user-visible text is Turkish. Money is `1.250,50 ₺`; dates are `gg.aa.yyyy`.
- Amounts are integer kuruş (`Money`), never `double` (İK-2). Timestamps are shown in
  Europe/Istanbul time (UTC+3, fixed offset).

## Run

```bash
cd mobile
flutter pub get
flutter run -d macos                                   # desktop, localhost backend
flutter run -d <android-emulator> \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000      # default on Android emulators
flutter run -d <ios-simulator>                         # default http://localhost:8000
flutter analyze                                        # must report "No issues found!"
flutter test                                           # unit and widget tests
```

Start the backend first (see `../SETUP.md`). Demo accounts are on the login screen
(`ayse@demo.cuzdan-kocu.app` / `demo123`, and the other seeded profiles).

## Layout

```
lib/
  main.dart                  ProviderScope + SharedPreferences override
  app/                       app.dart (MaterialApp.router, Turkish locale, themes),
                             router.dart (auth redirects, shell branches),
                             app_shell.dart (bottom bar, kid-aware), more_screen.dart ("Daha")
  core/
    config/app_config.dart   API base URL (API_BASE_URL dart-define)
    api/                     ApiClient (JSON/multipart/bytes), ChatStreamClient (SSE), ApiException
    models/                  DTOs parsed from the API (see "Models" below)
    format/                  Money (kuruş), date helpers (Istanbul)
    auth/                    AuthController/AuthState, AuthRepository, kid_mode.dart
    storage/                 SessionStore (secure), SharedPreferences provider
    theme/                   AppPalette (ThemeExtension: light, dark, kid light, kid dark), buildAppTheme
    widgets/                 shared ledger-style widgets (see "UI kit")
    navigation/web_routes.dart  maps web hrefs in chat/insights to mobile routes
    handoff/chat_handoff.dart   one-shot message handed to the chat tab
  features/<area>/
    presentation/            screens and widgets
    data/                    feature repositories/DTOs that the feature owns (optional)
    application/             feature Riverpod providers/controllers (optional)
```

## Core API (use these, do not re-implement)

- **HTTP:** `ref.watch(apiClientProvider)` → `ApiClient`:
  `getJson(path, {query, useActiveProfile, notifyUnauthorized})`,
  `postJson`, `patchJson`, `deleteJson(path, {body, ...})` (return `null` on 204),
  `postMultipart(path, {files, fields, ...})`, `getBytes(path, {query, ...})`,
  `postForBytes(path, {body, ...})`. Errors are always `ApiException(statusCode, message)`
  with a Turkish message. `statusCode == 0` means no connection.
  Pass `useActiveProfile: false` for parent-only family management (keeps the parent token).
- **Chat stream:** `ref.watch(chatStreamClientProvider).stream(ChatStreamRequest(...))` →
  `Stream<ChatEvent>` (`ChatMessageStartEvent`, `ChatToolCallEvent`, `ChatToolResultEvent`,
  `ChatImageEvent`, `ChatApprovalRequiredEvent`, `ChatDeltaEvent`, `ChatDoneEvent`).
- **Auth:** `ref.watch(authControllerProvider)` → `AuthState` (`isAuthenticated`, `user`,
  `identity` = active child profile or account, `activeProfile`).
  `ref.read(authControllerProvider.notifier)`: `login`, `register`, `logout`, `switchToChild(id)`,
  `clearActiveProfile()`, `refreshUser()`, `updateAccount(AccountUpdateInput)`,
  `deleteAccount(currentPassword:)`.
- **Scope:** `ref.watch(activeScopeProvider)` changes whenever the visible profile changes.
  Every data provider must watch it so the data refetches after a parent switches profiles.
- **Kid lite mode:** `ref.watch(isKidModeProvider)`. It is `age_status == minor` on the visible
  identity (not `role == child`). Kid mode changes palette, nav labels and some sections.
- **Chat handoff:** `ref.read(pendingChatMessageProvider.notifier).queue(text)` then
  `context.go('/chat')`. The chat screen sends it once.
- **Web links:** `mobileRouteFor(href)` maps `/goals?sekme=zarflar`-style paths to mobile routes.
- **Money:** `Money.formatApi('1250.50')` → `1.250,50 ₺`; `Money.formatKurus(kurus)`;
  `Money.parseInput('1.250,50 ₺')` → kuruş; `Money.toApi(kurus)` → `1250.50`;
  `Money.formatPercent('12.5')` → `+12,5%`; `MoneyText.api(amount)` / `MoneyText.kurus(k)`.
- **Dates:** `formatDate(instant)` → `15.05.2026`; `formatDateTime`, `formatTime`;
  `formatApiDate(raw)` (date or datetime string); `toApiDate(wall)`, `toApiDateTime(wall)`
  (wall = Istanbul wall-clock DateTime from a picker); `istanbulNow()`; `monthLabel(wall)`
  → `Mayıs 2026`; `istanbulDayKey(instant)`.

## Models (`lib/core/models`)

`AuthUser`, `TokenResponse`, `DemoAccount`, `AccountUpdateInput`; `Category`, `Transaction`,
`TransactionSummary` (+ `TransactionCategoryTotal`, `TransactionRiskyCategory`,
`TransactionBudgetEnvelope`), `TransactionCreateInput`, `TransactionUpdateInput`,
`ReceiptCandidate`, `ReceiptItem`, `Subscription`, `SubscriptionCreateInput`,
`SubscriptionUpdateInput`, `SavingGoal`, `SavingGoalProgress`; `ChatEvent` family,
`ChatStreamRequest`, `ChatChartSpec`, `ChatChartPoint`, `ConversationListItem`,
`ConversationMessages`, `ConversationMessage`, `ConversationAttachment` (`ChartAttachment`,
`ImageAttachment`, `ReportAttachment`); `FamilyMember`, `FamilyOverview`,
`FamilyMemberFinance`, `ChildCreateInput`, `ChildUpdateInput`; `ProactiveInsight`,
`MemoryEntry`, `VoiceSessionResponse`. Parsing is tolerant (`json_readers.dart`).

## UI kit (`lib/core/widgets`) and theme

- `AppPageScaffold(title:, eyebrow:, actions:, body:, floatingActionButton:)` — page chrome
  with the graph-paper background. Use it for every feature screen.
- `LedgerSheet` (ruled notebook card, red margin), `ReceiptTape` (torn-edge panel),
  `CashEnvelope` (zarf card), `StampLabel` (dashed stamp tag), `SectionHeader`,
  `MoneyText`, `EmptyState`, `ErrorState(message:, onRetry:)`, `LoadingBlock`,
  `Reveal` (one-time fade-rise), `showAppMessage(context, text, isError:)`,
  `showConfirmDialog(context, title:, message:, ...)`, `ActiveProfileBanner`.
- Colors: `context.palette` (`AppPalette`): `primary` (ink green), `accent` (gold),
  `destructive`, `muted`, `mutedForeground`, `border`, `card`, `background`,
  `ledgerSurface`, `envelopeSurface`, `income`, `expense`, `accumulation` (birikim), `reduction`
  (tasarruf). Kid mode swaps the palette and radii automatically.
- Text: `Theme.of(context).textTheme` (`headlineSmall`, `titleLarge`, `titleMedium`, `bodyMedium`,
  `labelSmall`, ...). Fonts: Afacad (body) and Commissioner (display) via `fontVariations`.
- Forms and secondary flows use bottom sheets or dialogs. Lists use `ListView`/`SliverList`
  with pull-to-refresh where the web reloads. Charts use `fl_chart`.

## Ownership rules for feature work

- Only edit files inside your feature folder. Do not edit `lib/core/**`, `lib/app/**`,
  `pubspec.yaml`, or other features. Ask for core changes in your final report.
- Shared stubs with fixed public signatures (other features call them):
  `features/chat/application/chat_controller.dart` (`ChatController.send`, `approve`,
  `startNewConversation`, `resumeConversation`), `features/chat/presentation/chat_chart_view.dart`
  (`ChatChartView`), `features/chat/presentation/chat_attachment_view.dart`
  (`ChatAttachmentView`), `features/voice/presentation/speak_button.dart` (`SpeakButton`),
  `features/voice/presentation/voice_composer_controls.dart` (`VoiceMicButton`,
  `VoiceSessionButton`, `VoiceSessionStrip`), `features/goals/presentation/envelopes_tab.dart`
  (`EnvelopesTab`), `features/transactions/presentation/transaction_edit_sheet.dart`
  (`showTransactionEditSheet`), `features/notifications/presentation/notifications.dart`
  (`NotificationBell`, `showNotificationsSheet`). Replace the bodies; keep the signatures.
- Name private helper classes with a leading underscore. Do not export names that clash
  with `core/models` classes.

## Quality bar

- `flutter analyze` must stay at "No issues found!" (strict casts, inference and raw types).
- No `dynamic` leaks, no `FontWeight` overrides, no hard-coded Turkish-incompatible text.
- Guard `BuildContext` use after `await` with `if (!context.mounted) return;`.
- Dispose controllers/timers/recorders in `dispose`. Cancel stream subscriptions.
- Never log tokens, API keys, receipt images or raw OCR data (İK-15).
- Every list/detail screen must handle loading, empty, error and retry states.

## Verification

- `flutter analyze` (zero issues), `flutter test` (unit + widget tests under `test/`).
- `flutter build macos --debug` for a native build check; `flutter run -d macos` against
  a running backend for end-to-end checks.
- `flutter test integration_test/app_flow_test.dart -d macos` walks every web area on a
  390x844 phone layout against a running backend with demo data. It prints `SHOTS_DIR`,
  where the screenshots are written.
