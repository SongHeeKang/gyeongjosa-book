// 구매 · 구매 복원 (실제 결제 없이 가짜 결제 서비스로): 기획서 3-6 · 5
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gyeongjosa/services/app_config.dart';
import 'package:gyeongjosa/services/pro_service.dart';
import 'package:gyeongjosa/services/purchase_service.dart';
import 'package:gyeongjosa/services/settings_service.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

PurchaseDetails purchase(PurchaseStatus status,
        {String id = AppConfig.proProductId, bool needsAck = false}) =>
    PurchaseDetails(
      productID: id,
      verificationData: PurchaseVerificationData(
          localVerificationData: '', serverVerificationData: '', source: 'google_play'),
      transactionDate: '0',
      status: status,
    )..pendingCompletePurchase = needsAck;

class FakeStore implements StoreClient {
  final stream = StreamController<List<PurchaseDetails>>.broadcast();
  bool available = true;

  /// null이면 조회 실패
  List<PurchaseDetails>? past = [];

  /// restorePurchases()를 부르면 stream으로 보낼 것. null이면 아무것도 보내지 않음
  List<PurchaseDetails>? onRestore = [];
  Object? restoreError;
  int restoreCalls = 0;
  final completed = <PurchaseDetails>[];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => stream.stream;
  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(productDetails: [
        ProductDetails(
            id: AppConfig.proProductId,
            title: '프로',
            description: '',
            price: '₩4,900',
            rawPrice: 4900,
            currencyCode: 'KRW'),
      ], notFoundIDs: []);
  @override
  Future<bool> buyNonConsumable(PurchaseParam param) async => true;
  @override
  Future<void> completePurchase(PurchaseDetails p) async => completed.add(p);
  @override
  Future<void> restorePurchases() async {
    restoreCalls++;
    if (restoreError != null) throw restoreError!;
    final list = onRestore;
    if (list != null) scheduleMicrotask(() => stream.add(list));
  }

  @override
  Future<List<PurchaseDetails>?> queryPastPurchases() async => past;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeStore store;
  late ProviderContainer c;

  Future<void> start({bool cachedPro = false}) async {
    SharedPreferences.setMockInitialValues(
        {if (cachedPro) 'flutter.${PrefKeys.proPurchased}': true});
    final prefs = await SharedPreferences.getInstance();
    c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      storeClientProvider.overrideWithValue(store),
    ]);
    addTearDown(c.dispose);
    // 화면이 듣고 있는 것처럼 (Notifier가 사라지지 않게)
    c.listen(purchaseProvider, (_, _) {});
  }

  bool isPro() => c.read(proProvider).purchased;
  String? message() => c.read(purchaseProvider).message;
  PurchaseController ctl() => c.read(purchaseProvider.notifier);

  setUp(() {
    store = FakeStore();
    PurchaseController.restoreWait = const Duration(milliseconds: 200);
  });

  test('① 상품 ID는 pro_lifetime 하나', () {
    expect(AppConfig.proProductId, 'pro_lifetime');
  });

  group('② 앱 시작 때 구매 내역 다시 확인 (Play 값이 우선, 캐시는 보조)', () {
    test('Play에 구매가 있으면 켜고, 확인 안 된 구매는 확인한다', () async {
      final p = purchase(PurchaseStatus.purchased, needsAck: true);
      store.past = [p];
      await start();
      await ctl().init();
      expect(isPro(), isTrue);
      expect(store.completed, [p]);
      expect(c.read(purchaseProvider).priceText, '₩4,900');
    });

    test('캐시가 프로여도 Play에 구매가 없으면(환불 등) 끈다', () async {
      store.past = [];
      await start(cachedPro: true);
      await ctl().init();
      expect(isPro(), isFalse);
    });

    test('Play 조회 실패 · 연결 안 됨이면 캐시 그대로', () async {
      store.past = null;
      await start(cachedPro: true);
      await ctl().init();
      expect(isPro(), isTrue);

      store = FakeStore()..available = false;
      await start(cachedPro: true);
      await ctl().init();
      expect(isPro(), isTrue);
    });

    test('⑥ Play에 결제 중(pending)만 있으면 켜지 않고, 확인도 하지 않는다', () async {
      store.past = [purchase(PurchaseStatus.pending, needsAck: true)];
      await start();
      await ctl().init();
      expect(isPro(), isFalse);
      expect(store.completed, isEmpty);
    });
  });

  group('③ ④ ⑤ 구매 복원', () {
    test('restorePurchases()를 부르고 restored를 받으면 켠다 + 확인(acknowledge)', () async {
      final p = purchase(PurchaseStatus.restored, needsAck: true);
      await start();
      await ctl().init();
      store.onRestore = [p];
      await ctl().restore();
      expect(store.restoreCalls, 1);
      expect(isPro(), isTrue);
      expect(store.completed, [p]);
      expect(message(), PurchaseController.restoredMessage);
      expect(c.read(purchaseProvider).busy, isFalse);
    });

    test('복원 때 purchased로 와도 켠다', () async {
      await start();
      await ctl().init();
      store.onRestore = [purchase(PurchaseStatus.purchased)];
      await ctl().restore();
      expect(isPro(), isTrue);
      expect(message(), PurchaseController.restoredMessage);
    });

    test('복원할 구매가 없으면 "복원할 구매가 없어요" (빈 목록 · 아무것도 안 옴 · 다른 상품만)', () async {
      for (final list in [
        <PurchaseDetails>[],
        null,
        [purchase(PurchaseStatus.restored, id: 'other')],
      ]) {
        store = FakeStore()..onRestore = list;
        await start();
        await ctl().init();
        await ctl().restore();
        expect(isPro(), isFalse, reason: '$list');
        expect(message(), PurchaseController.nothingToRestoreMessage, reason: '$list');
      }
    });

    test('Google Play에 연결할 수 없으면(연결 안 됨 · 복원 중 오류) 안내', () async {
      store.available = false;
      await start();
      await ctl().init();
      await ctl().restore();
      expect(store.restoreCalls, 0);
      expect(message(), PurchaseController.noConnectionMessage);
      expect(c.read(purchaseProvider).busy, isFalse);

      store = FakeStore()
        ..restoreError = PlatformException(code: 'BILLING_UNAVAILABLE');
      await start();
      await ctl().init();
      await ctl().restore();
      expect(message(), PurchaseController.noConnectionMessage);
    });

    test('⑥ 복원 결과가 결제 중(pending)이면 켜지 않는다', () async {
      await start();
      await ctl().init();
      store.onRestore = [purchase(PurchaseStatus.pending, needsAck: true)];
      await ctl().restore();
      expect(isPro(), isFalse);
      expect(store.completed, isEmpty);
      expect(message(), PurchaseController.nothingToRestoreMessage);
    });
  });

  group('구매 (purchaseStream)', () {
    test('④ purchased면 확인(acknowledge)하고 켠다', () async {
      await start();
      await ctl().init();
      final p = purchase(PurchaseStatus.purchased, needsAck: true);
      store.stream.add([p]);
      await pumpEventQueue();
      expect(isPro(), isTrue);
      expect(store.completed, [p]);
      expect(message(), PurchaseController.purchasedMessage);
    });

    test('⑥ pending이면 켜지 않고 안내만, 나중에 purchased가 오면 켠다', () async {
      await start();
      await ctl().init();
      store.stream.add([purchase(PurchaseStatus.pending)]);
      await pumpEventQueue();
      expect(isPro(), isFalse);
      expect(message(), PurchaseController.pendingMessage);
      store.stream.add([purchase(PurchaseStatus.purchased, needsAck: true)]);
      await pumpEventQueue();
      expect(isPro(), isTrue);
      expect(store.completed.length, 1);
    });

    test('취소 · 오류는 켜지 않는다', () async {
      await start();
      await ctl().init();
      store.stream.add([purchase(PurchaseStatus.canceled)]);
      store.stream.add([purchase(PurchaseStatus.error)]);
      await pumpEventQueue();
      expect(isPro(), isFalse);
    });
  });
}
