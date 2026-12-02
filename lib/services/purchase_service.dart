import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'app_config.dart';
import 'pro_service.dart';

class PurchaseUiState {
  final bool available;
  final bool busy;
  final ProductDetails? product;

  /// 화면에 한 번 보여줄 안내 문구 (스낵바)
  final String? message;
  final int messageId;

  const PurchaseUiState({
    this.available = false,
    this.busy = false,
    this.product,
    this.message,
    this.messageId = 0,
  });

  String get priceText => product?.price ?? AppConfig.proFallbackPrice;

  PurchaseUiState copyWith({
    bool? available,
    bool? busy,
    ProductDetails? product,
    String? message,
  }) =>
      PurchaseUiState(
        available: available ?? this.available,
        busy: busy ?? this.busy,
        product: product ?? this.product,
        message: message ?? this.message,
        messageId: message != null ? messageId + 1 : messageId,
      );
}

/// 결제 서비스(Google Play)와 이야기하는 부분. 테스트에서는 가짜로 바꿔 끼운다([storeClientProvider]).
abstract class StoreClient {
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<bool> isAvailable();
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids);
  Future<bool> buyNonConsumable(PurchaseParam param);
  Future<void> completePurchase(PurchaseDetails purchase);

  /// 지난 구매를 다시 보내 달라고 한다. 결과는 [purchaseStream]으로 restored 상태로 온다.
  Future<void> restorePurchases();

  /// Play에 남아 있는 구매 내역. 조회에 실패하면 null(오프라인 등)
  Future<List<PurchaseDetails>?> queryPastPurchases();
}

/// 실제 in_app_purchase
class PlayStoreClient implements StoreClient {
  InAppPurchase get _iap => InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _iap.purchaseStream;
  @override
  Future<bool> isAvailable() => _iap.isAvailable();
  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) =>
      _iap.queryProductDetails(ids);
  @override
  Future<bool> buyNonConsumable(PurchaseParam param) =>
      _iap.buyNonConsumable(purchaseParam: param);
  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      _iap.completePurchase(purchase);
  @override
  Future<void> restorePurchases() => _iap.restorePurchases();

  @override
  Future<List<PurchaseDetails>?> queryPastPurchases() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    final result = await _iap
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .queryPastPurchases();
    if (result.error != null) return null;
    return result.pastPurchases;
  }
}

final storeClientProvider = Provider<StoreClient>((ref) => PlayStoreClient());

/// Google Play 결제 (in_app_purchase) 처리.
/// - 앱 시작 때 [init]으로 Play의 구매 내역을 다시 확인해 isPro를 맞춘다(Play 값이 우선, 기기 캐시는 조회 실패 때만)
/// - [restore]: restorePurchases() → purchaseStream의 restored · purchased로 isPro를 켠다
/// - 구매 · 복원 모두 확인(acknowledge = completePurchase). 안 하면 3일 뒤 자동 환불된다
/// - 결제 중(pending)은 프로로 켜지 않는다
class PurchaseController extends Notifier<PurchaseUiState> {
  static const noConnectionMessage =
      'Google Play에 연결할 수 없어요. 잠시 뒤 다시 시도해 주세요';
  static const nothingToRestoreMessage = '복원할 구매가 없어요';
  static const restoredMessage = '구매를 복원했어요. 프로 기능을 모두 쓸 수 있어요.';
  static const purchasedMessage = '프로가 켜졌어요. 감사합니다!';
  static const pendingMessage = '결제를 처리하고 있어요. 완료되면 자동으로 프로가 켜져요.';

  /// 복원 결과(restored)가 purchaseStream으로 오기를 기다리는 시간
  static Duration restoreWait = const Duration(seconds: 5);

  StreamSubscription<List<PurchaseDetails>>? _sub;
  StoreClient get _store => ref.read(storeClientProvider);

  /// 복원 중이면 purchaseStream 결과를 여기에 모은다
  Completer<bool>? _restoring;

  @override
  PurchaseUiState build() {
    ref.onDispose(() => _sub?.cancel());
    return const PurchaseUiState();
  }

  void _listen() {
    _sub ??= _store.purchaseStream.listen(
      _onPurchases,
      onError: (Object e) {
        _finishRestore(false);
        _say('결제 처리 중 오류가 났어요: $e', busy: false);
      },
    );
  }

  Future<void> init() async {
    try {
      _listen();
      final available = await _store.isAvailable();
      state = state.copyWith(available: available);
      if (!available) return; // 연결 못 하면 기기 캐시 그대로

      final response =
          await _store.queryProductDetails({AppConfig.proProductId});
      if (response.productDetails.isNotEmpty) {
        state = state.copyWith(product: response.productDetails.first);
      }
      await _refreshFromPastPurchases();
    } catch (e) {
      debugPrint('결제 초기화 실패: $e');
    }
  }

  static bool _owns(PurchaseDetails p) =>
      p.productID == AppConfig.proProductId &&
      (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored);

  /// 결제 중(pending)은 아직 확인할 수 없다. 그 밖에 확인이 남은 구매는 모두 확인한다.
  Future<void> _acknowledge(PurchaseDetails p) async {
    if (p.pendingCompletePurchase && p.status != PurchaseStatus.pending) {
      await _store.completePurchase(p);
    }
  }

  /// Google Play에 남아 있는 구매 내역을 직접 조회해 isPro를 맞춘다(Play 값 우선).
  /// 조회 자체가 실패하면(오프라인 등) 기기에 저장된 값을 그대로 쓴다.
  Future<bool?> _refreshFromPastPurchases() async {
    final past = await _store.queryPastPurchases();
    if (past == null) return null;
    var owned = false;
    for (final p in past) {
      if (_owns(p)) owned = true;
      // 아직 확인(acknowledge)되지 않은 구매가 있으면 처리 (3일 안에 안 하면 자동 환불됨)
      await _acknowledge(p);
    }
    await ref.read(proProvider.notifier).setPurchased(owned);
    return owned;
  }

  Future<void> buy() async {
    if (!state.available) {
      _say('지금은 결제를 사용할 수 없어요. Play 스토어에서 설치한 앱인지 확인해 주세요.');
      return;
    }
    var product = state.product;
    if (product == null) {
      final response =
          await _store.queryProductDetails({AppConfig.proProductId});
      if (response.productDetails.isEmpty) {
        _say('상품 정보를 불러오지 못했어요. 잠시 후 다시 시도해 주세요.');
        return;
      }
      product = response.productDetails.first;
      state = state.copyWith(product: product);
    }
    state = state.copyWith(busy: true);
    try {
      _listen();
      await _store.buyNonConsumable(PurchaseParam(productDetails: product));
    } catch (e) {
      _say('결제를 시작하지 못했어요: $e', busy: false);
    }
  }

  /// 설정 · 결제 화면의 [구매 복원]
  Future<void> restore() async {
    if (_restoring != null) return;
    state = state.copyWith(busy: true);
    try {
      // 앱을 켤 때 연결하지 못했으면 다시 확인한다
      final available = state.available || await _store.isAvailable();
      state = state.copyWith(available: available);
      if (!available) {
        _say(noConnectionMessage, busy: false);
        return;
      }
      _listen();
      final done = _restoring = Completer<bool>();
      await _store.restorePurchases();
      // restored 결과는 purchaseStream으로 온다. 아무것도 오지 않으면 복원할 구매가 없는 것
      final found = await done.future
          .timeout(restoreWait, onTimeout: () => false);
      _restoring = null;
      _say(found ? restoredMessage : nothingToRestoreMessage, busy: false);
    } catch (e) {
      debugPrint('구매 복원 실패: $e');
      _restoring = null;
      _say(noConnectionMessage, busy: false);
    }
  }

  void _finishRestore(bool found) {
    final r = _restoring;
    if (r != null && !r.isCompleted) r.complete(found);
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    final restoring = _restoring != null;
    var found = false;
    for (final p in purchases) {
      if (p.productID != AppConfig.proProductId) {
        await _acknowledge(p);
        continue;
      }
      switch (p.status) {
        case PurchaseStatus.pending:
          // 결제 중: 프로로 켜지 않는다
          if (!restoring) _say(pendingMessage);
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          // 구매 확인(acknowledge)을 먼저 하고 프로를 켠다
          await _acknowledge(p);
          await ref.read(proProvider.notifier).setPurchased(true);
          found = true;
          if (!restoring) _say(purchasedMessage, busy: false);
          continue;
        case PurchaseStatus.error:
          if (!restoring) {
            _say('결제에 실패했어요. ${p.error?.message ?? ''}'.trim(), busy: false);
          }
        case PurchaseStatus.canceled:
          if (!restoring) state = state.copyWith(busy: false);
      }
      await _acknowledge(p);
    }
    if (restoring) _finishRestore(found);
  }

  void _say(String message, {bool? busy}) {
    state = state.copyWith(message: message, busy: busy);
  }
}

final purchaseProvider =
    NotifierProvider<PurchaseController, PurchaseUiState>(
        PurchaseController.new);
