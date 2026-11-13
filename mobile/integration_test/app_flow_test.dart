import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuzdan_kocu/app/app.dart';
import 'package:cuzdan_kocu/app/more_screen.dart';
import 'package:cuzdan_kocu/core/models/auth_models.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';
import 'package:cuzdan_kocu/core/storage/session_store.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_controller.dart';

/// Keeps the session in memory so the test never reads or writes the keychain.
class _MemorySessionStore extends SessionStore {
  String? _token;
  AuthUser? _user;
  String? _activeToken;
  AuthUser? _activeUser;

  @override
  Future<StoredSession?> read() async {
    final token = _token;
    final user = _user;
    if (token == null || user == null) return null;
    return StoredSession(
      token: token,
      user: user,
      activeToken: _activeToken,
      activeUser: _activeUser,
    );
  }

  @override
  Future<void> writeSession(String token, AuthUser user) async {
    _token = token;
    _user = user;
    _activeToken = null;
    _activeUser = null;
  }

  @override
  Future<void> writeActiveProfile(String token, AuthUser user) async {
    _activeToken = token;
    _activeUser = user;
  }

  @override
  Future<void> writeUser(AuthUser user) async {
    _user = user;
  }

  @override
  Future<void> writeActiveUser(AuthUser user) async {
    _activeUser = user;
  }

  @override
  Future<void> clearActiveProfile() async {
    _activeToken = null;
    _activeUser = null;
  }

  @override
  Future<void> clear() async {
    _token = null;
    _user = null;
    _activeToken = null;
    _activeUser = null;
  }
}

final GlobalKey _captureKey = GlobalKey();
final Directory _shotDir = Directory('${Directory.systemTemp.path}/cuzdan_shots')
  ..createSync(recursive: true);

/// Phone-sized harness: the app is laid out at 390x844 logical pixels with iPhone
/// safe areas. FittedBox only scales the window copy down; the captured boundary is
/// rendered at its true phone size.
Widget _phone(SharedPreferences prefs, SessionStore store) {
  return Center(
    child: FittedBox(
      fit: BoxFit.contain,
      child: MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          devicePixelRatio: 2,
          padding: EdgeInsets.only(top: 47, bottom: 34),
          viewPadding: EdgeInsets.only(top: 47, bottom: 34),
        ),
        child: RepaintBoundary(
          key: _captureKey,
          child: SizedBox(
            width: 390,
            height: 844,
            child: ProviderScope(
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                sessionStoreProvider.overrideWithValue(store),
              ],
              child: const CuzdanKocuApp(),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The first visit shows the onboarding tour (web parity). Skip it so the test can use the UI.
Future<void> _dismissTour(WidgetTester tester) async {
  for (var attempt = 0; attempt < 3; attempt++) {
    final skip = find.text('Şimdi atla');
    if (skip.evaluate().isEmpty) return;
    await tester.tap(skip.first, warnIfMissed: false);
    await _pumpFor(tester, 6);
  }
}

Future<void> _pumpFor(WidgetTester tester, int frames) async {
  for (var index = 0; index < frames; index++) {
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder, {int seconds = 30}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(deadline)) {
    await _pumpFor(tester, 2);
    if (finder.evaluate().isNotEmpty) return;
  }
  _dumpDiagnostics(tester);
  fail('Timed out after $seconds s waiting for $finder');
}

/// Prints the Koç state when a wait times out. Message text is left out on purpose,
/// so test logs never carry account data.
void _dumpDiagnostics(WidgetTester tester) {
  final app = find.byType(CuzdanKocuApp);
  if (app.evaluate().isEmpty) return;
  final container = ProviderScope.containerOf(tester.element(app));
  final chat = container.read(chatControllerProvider);
  debugPrint(
    'DIAG chat busy=${chat.isBusy} streaming=${chat.isStreaming} '
    'loading=${chat.isLoadingHistory} messages=${chat.messages.length} error=${chat.error}',
  );
}

Future<void> _waitForLoaded(WidgetTester tester, {int seconds = 30}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(deadline)) {
    await _pumpFor(tester, 2);
    final spinners =
        find.byType(CircularProgressIndicator).evaluate().length +
        find.byType(LinearProgressIndicator).evaluate().length;
    if (spinners == 0) break;
  }
  await _pumpFor(tester, 4);
}

Future<void> _enter(WidgetTester tester, String label, String value) async {
  final field = find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );
  await tester.enterText(field.first, value);
  await tester.pump();
}

Future<void> _tabTo(WidgetTester tester, String label) async {
  await _dismissTour(tester);
  final tab = find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );
  await tester.tap(tab.first);
  await _waitForLoaded(tester);
  await _dismissTour(tester);
}

Future<void> _shot(WidgetTester tester, String name) async {
  await _pumpFor(tester, 6);
  final boundary = _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: 2);
  final ByteData? bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('${_shotDir.path}/$name.png');
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
  debugPrint('SCREENSHOT ${file.path} (${file.lengthSync()} bytes)');
}

/// Scrolls the Daha list (the MoreScreen's own scrollable) until [text] is visible.
Future<void> _scrollMore(WidgetTester tester, String text) async {
  final scrollable = find
      .descendant(of: find.byType(MoreScreen), matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(find.text(text), 200, scrollable: scrollable);
  await _pumpFor(tester, 4);
}

/// Waits until [finder] is gone, such as a snackbar that hides itself after a few seconds.
/// The snackbar sits over the bottom of the list, so taps there would hit it instead.
Future<void> _waitUntilGone(WidgetTester tester, Finder finder, {int seconds = 15}) async {
  final deadline = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(deadline) && finder.evaluate().isNotEmpty) {
    await _pumpFor(tester, 2);
  }
  expect(finder, findsNothing);
}

/// Drags the pushed page (its RefreshIndicator is the newest one in the tree) until [text] is
/// built. The page is a lazy list, so rows below the fold do not exist until it scrolls.
Future<void> _scrollPageTo(WidgetTester tester, String text) async {
  final view = find.byType(RefreshIndicator).last;
  for (var attempt = 0; attempt < 30 && find.text(text).evaluate().isEmpty; attempt++) {
    await tester.drag(view, const Offset(0, -300));
    await _pumpFor(tester, 2);
  }
  expect(find.text(text), findsWidgets);
  await _pumpFor(tester, 4);
}

/// Pops the pushed page through go_router (the macOS target uses Cupertino back
/// buttons, and a raw Navigator pop would bypass the route matches).
void _popPage(WidgetTester tester) {
  GoRouter.of(tester.element(find.byType(AppPageScaffold).first)).pop();
}

Future<void> _login(WidgetTester tester, String email) async {
  await _enter(tester, 'E-posta', email);
  await _enter(tester, 'Şifre', 'demo123');
  await tester.tap(find.text('Giriş yap').first);
  await _waitFor(tester, find.byType(NavigationBar), seconds: 40);
  await _waitForLoaded(tester);
  await _dismissTour(tester);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  debugPrint('SHOTS_DIR=${_shotDir.path}');

  testWidgets('every web area renders on the phone layout with live data', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final store = _MemorySessionStore();
    await tester.pumpWidget(_phone(prefs, store));

    await _waitFor(tester, find.text('Giriş yap'));
    await _waitForLoaded(tester, seconds: 20);
    await _shot(tester, '01_giris');

    await _login(tester, 'ayse@demo.cuzdan-kocu.app');
    await _shot(tester, '02_panel');

    await _tabTo(tester, 'İşlemler');
    await _shot(tester, '03_islemler');

    await _tabTo(tester, 'Hedefler');
    await _shot(tester, '04_hedefler');

    await tester.tap(find.text('Zarflar').first);
    await _waitForLoaded(tester);
    await _enter(tester, 'Zarf adı', 'ma');
    await _pumpFor(tester, 4);
    expect(find.text('Market'), findsWidgets);
    await _shot(tester, '04b_zarf_oneri');
    await _enter(tester, 'Zarf adı', '');
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(tester, 4);

    await _tabTo(tester, 'Koç');
    await tester.tap(find.text('Yeni sohbet'));
    await _pumpFor(tester, 4);
    await _shot(tester, '05_koc_bos');
    expect(find.text('Sesli oku kapalı'), findsOneWidget);
    await tester.tap(find.text('Sesli oku kapalı'));
    await _pumpFor(tester, 2);
    expect(find.text('Sesli oku açık'), findsOneWidget);
    await tester.tap(find.text('Sesli oku açık'));
    await _pumpFor(tester, 2);
    expect(find.text('Sesli oku kapalı'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Market harcamam ne kadar?');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded).first);
    await _waitFor(tester, find.text('Market harcamam ne kadar?'), seconds: 20);
    await _pumpFor(tester, 40);
    await _shot(tester, '06_koc_yanit');

    await _tabTo(tester, 'Daha');
    await _shot(tester, '07_daha');

    await _scrollMore(tester, 'Aile');
    await tester.tap(find.text('Aile').first);
    await _waitForLoaded(tester);
    await _shot(tester, '08_aile');
    await _scrollPageTo(tester, 'Bu profile geç');
    await tester.ensureVisible(find.text('Bu profile geç').first);
    await _pumpFor(tester, 2);
    await tester.tap(find.text('Bu profile geç').first);
    await _waitFor(tester, find.text('Aile profili:'), seconds: 20);
    expect(find.text('Aile profili:'), findsWidgets);
    await _shot(tester, '08b_aile_profili');
    _popPage(tester);
    await _pumpFor(tester, 6);

    await _scrollMore(tester, 'Hesap bilgileri');
    await tester.tap(find.text('Hesap bilgileri').first);
    await _waitForLoaded(tester);
    expect(find.text('Ayşe Yılmaz'), findsWidgets);
    expect(find.text('Aile profili:'), findsWidgets);
    await _shot(tester, '09_hesap_aile_profili');
    _popPage(tester);
    await _pumpFor(tester, 6);

    await tester.tap(find.text('Dön').first);
    await _waitForLoaded(tester);
    expect(find.text('Aile profili:'), findsNothing);
    await _waitUntilGone(tester, find.text('Ebeveyn profiline dönüldü.'));

    await _scrollMore(tester, 'Çıkış yap');
    await tester.tap(find.text('Çıkış yap').first);
    await _pumpFor(tester, 6);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Çıkış yap')).first,
    );
    await _waitFor(tester, find.text('Giriş yap'), seconds: 20);
    await _pumpFor(tester, 6);

    await _login(tester, 'elif@demo.cuzdan-kocu.app');
    await _shot(tester, '10_cocuk_panel');

    await tester.tap(find.byTooltip('Gelir / Gider').first);
    await _waitForLoaded(tester);
    expect(find.text('Gelir ve giderleri ayrı ayrı incele.'), findsOneWidget);
    await _shot(tester, '10b_cocuk_gelir_gider');
    _popPage(tester);
    await _pumpFor(tester, 6);

    await tester.tap(find.byTooltip('Tema: açık (karanlığa geç)').first);
    await _pumpFor(tester, 6);
    await _shot(tester, '10c_cocuk_karanlik');
    await tester.tap(find.byTooltip('Tema: koyu (açığa geç)').first);
    await _pumpFor(tester, 6);

    await _tabTo(tester, 'Hedefim');
    await _shot(tester, '11_cocuk_hedefim');

    await _tabTo(tester, 'Öğren');
    await _shot(tester, '12_cocuk_ogren');

    await _tabTo(tester, 'Koç');
    expect(find.text('Sesli oku açık'), findsOneWidget);
    await _shot(tester, '13_cocuk_koc');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
