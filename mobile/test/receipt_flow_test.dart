import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/receipts/receipt_uploader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

const parent = AuthUser(
  id: 'parent',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'child',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  financeLevel: 'child',
  isDemo: false,
);
const candidate = ReceiptCandidate(
  merchant: 'Market',
  amount: '125.50',
  occurredAt: '2026-05-15T10:00:00Z',
  categoryId: 'missing',
  categoryName: 'Market',
  description: 'OCR açıklaması',
  receiptImageUrl: 'https://example.com/receipt.png',
  rawOcrData: {'source': 'test'},
  items: [],
  confidence: '0.9',
);
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lXcAAAAASUVORK5CYII=',
);

class TestImage extends XFile {
  TestImage() : super('fis.png');
  @override
  Future<Uint8List> readAsBytes() async => png;
}

class TestSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: parent, token: 'p', restoring: false);
  void switchChild() =>
      state = state.copyWith(activeProfileUser: child, activeProfileToken: 'c');
}

ApiClient api() => ApiClient(SessionController(), tokenOverride: 'unused');

class FakeCategories extends CategoryService {
  FakeCategories() : super(api());
  @override
  Future<List<Category>> list() async => [];
}

class FakeReceipt extends ReceiptService {
  FakeReceipt() : super(api());
  final uploaded = <String>[];
  Completer<ReceiptCandidate>? gate;
  @override
  Future<ReceiptCandidate> upload(
    Uint8List bytes,
    String filename,
    String contentType,
  ) {
    uploaded.add('$filename $contentType ${bytes.length}');
    return gate?.future ?? Future.value(candidate);
  }
}

class FakeTransactions extends TransactionService {
  FakeTransactions() : super(api());
  final writes = <Map<String, dynamic>>[];
  bool failWrite = false;
  @override
  Future<Transaction> create(Map<String, dynamic> payload) async {
    writes.add(payload);
    if (failWrite) throw ApiException(500, 'Kayıt yazılamadı.');
    return Transaction(
      id: 't',
      userId: 'parent',
      amount: payload['amount'] as String,
      type: 'expense',
      merchant: payload['merchant'] as String?,
      occurredAt: payload['occurred_at'] as String,
      source: 'receipt_ocr',
    );
  }
}

Widget app(
  ProviderContainer container, {
  required Future<XFile?> Function(ImageSource) picker,
}) => UncontrolledProviderScope(
  container: container,
  child: MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: ReceiptUploader(pickImage: picker)),
    ),
  ),
);
ProviderContainer services(FakeReceipt receipt, FakeTransactions tx) =>
    ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(TestSession.new),
        categoryServiceProvider.overrideWithValue(FakeCategories()),
        receiptServiceProvider.overrideWithValue(receipt),
        transactionServiceProvider.overrideWithValue(tx),
      ],
    );
Future<void> chooseGallery(WidgetTester tester) async {
  await tester.tap(find.text('Fiş fotoğrafı ekle'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Galeriden seç'));
  await tester.pumpAndSettle();
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'receipt selection opens review and confirmation cannot be repeated at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final receipt = FakeReceipt();
        final tx = FakeTransactions();
        final container = services(receipt, tx);
        addTearDown(container.dispose);
        await tester.pumpWidget(
          app(container, picker: (_) async => TestImage()),
        );
        await tester.pump();
        await chooseGallery(tester);
        expect(receipt.uploaded.single, 'fis.png image/png ${png.length}');
        expect(find.text('Fişi onayla'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Fişi işleme dönüştür'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Fişi işleme dönüştür'));
        await tester.pumpAndSettle();
        expect(tx.writes, hasLength(1));
        expect(tx.writes.single['amount'], '125.50');
        expect(tx.writes.single['category_id'], isNull);
        expect(tx.writes.single['raw_ocr_data'], {'source': 'test'});
        expect(tx.writes.single['description'], 'OCR açıklaması');
        expect(find.text('Fiş işleme dönüştü.'), findsOneWidget);
        expect(find.text('Önizlemeyi aç'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets('failed save stays in review and reports its error there', (
    tester,
  ) async {
    final receipt = FakeReceipt();
    final tx = FakeTransactions()..failWrite = true;
    final container = services(receipt, tx);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, picker: (_) async => TestImage()));
    await tester.pump();
    await chooseGallery(tester);
    await tester.ensureVisible(find.text('Fişi işleme dönüştür'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fişi işleme dönüştür'));
    await tester.pumpAndSettle();
    expect(find.text('Kayıt yazılamadı.'), findsOneWidget);
    expect(find.text('Fişi onayla'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('late OCR result is not shown after changing profile', (
    tester,
  ) async {
    final receipt = FakeReceipt()..gate = Completer<ReceiptCandidate>();
    final tx = FakeTransactions();
    final container = services(receipt, tx);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, picker: (_) async => TestImage()));
    await tester.pump();
    await tester.tap(find.text('Fiş fotoğrafı ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galeriden seç'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(receipt.uploaded, hasLength(1));
    (container.read(sessionProvider.notifier) as TestSession).switchChild();
    await tester.pump();
    receipt.gate!.complete(candidate);
    await tester.pumpAndSettle();
    expect(find.text('Fişi onayla'), findsNothing);
    expect(find.text('Önizlemeyi aç'), findsNothing);
    expect(tx.writes, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'open receipt review is closed and cleared when the profile switches',
    (tester) async {
      final receipt = FakeReceipt();
      final tx = FakeTransactions();
      final container = services(receipt, tx);
      addTearDown(container.dispose);
      await tester.pumpWidget(app(container, picker: (_) async => TestImage()));
      await tester.pump();
      await chooseGallery(tester);
      expect(find.text('Fişi onayla'), findsOneWidget);
      (container.read(sessionProvider.notifier) as TestSession).switchChild();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Fişi onayla'), findsNothing);
      expect(find.text('Önizlemeyi aç'), findsNothing);
      expect(tx.writes, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('zero amount cannot be submitted', (tester) async {
    final receipt = FakeReceipt();
    final tx = FakeTransactions();
    final container = services(receipt, tx);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, picker: (_) async => TestImage()));
    await tester.pump();
    await chooseGallery(tester);
    await tester.enterText(find.byType(TextField).at(1), '0');
    await tester.ensureVisible(find.text('Fişi işleme dönüştür'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fişi işleme dönüştür'));
    await tester.pump();
    expect(tx.writes, isEmpty);
    expect(find.text('Tutarı 1250,50 biçiminde girer misin?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
