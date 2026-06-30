/// One-time (non-consumable) unlock via StoreKit / Google Play Billing.
///
/// The app is free to browse the model library; running forecasts is gated
/// behind a single non-consumable in-app product (`PurchaseManager.productId`).
/// Configure this same id in App Store Connect and the Google Play Console as a
/// **non-consumable** / **one-time** managed product.
///
/// Purchases are restored automatically on a fresh install because both stores
/// re-deliver owned non-consumables to `purchaseStream` on `restorePurchases()`.
/// We additionally cache the entitlement locally so the paywall does not flash
/// on launch.
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PurchaseManager extends ChangeNotifier {
  /// Must match the product id registered in both stores.
  static const String productId = 'dsge_forecaster_pro_unlock';
  static const String _prefsKey = 'entitlement_unlocked';

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  bool _available = false;
  bool _unlocked = false;
  bool _pending = false;
  ProductDetails? _product;
  String? _lastError;

  bool get available => _available;
  bool get unlocked => _unlocked;
  bool get pending => _pending;
  ProductDetails? get product => _product;
  String? get lastError => _lastError;
  String get priceLabel => _product?.price ?? '—';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _unlocked = prefs.getBool(_prefsKey) ?? false;
    notifyListeners();

    _available = await _iap.isAvailable();
    if (!_available) {
      notifyListeners();
      return;
    }

    _sub = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _sub?.cancel(),
      onError: (e) {
        _lastError = '$e';
        notifyListeners();
      },
    );

    final response = await _iap.queryProductDetails({productId});
    if (response.productDetails.isNotEmpty) {
      _product = response.productDetails.first;
    } else {
      _lastError = 'Product "$productId" not found in the store.';
    }
    // Ask the store to re-deliver any previously owned entitlement.
    await _iap.restorePurchases();
    notifyListeners();
  }

  Future<void> buy() async {
    if (!_available || _product == null) {
      _lastError = 'Store not available.';
      notifyListeners();
      return;
    }
    _pending = true;
    notifyListeners();
    final param = PurchaseParam(productDetails: _product!);
    await _iap.buyNonConsumable(purchaseParam: param);
  }

  Future<void> restore() async {
    if (!_available) return;
    await _iap.restorePurchases();
  }

  Future<void> _onPurchaseUpdate(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != productId) continue;
      switch (p.status) {
        case PurchaseStatus.pending:
          _pending = true;
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _grant();
          _pending = false;
          break;
        case PurchaseStatus.error:
          _lastError = p.error?.message ?? 'Purchase failed.';
          _pending = false;
          break;
        case PurchaseStatus.canceled:
          _pending = false;
          break;
      }
      if (p.pendingCompletePurchase) {
        await _iap.completePurchase(p);
      }
    }
    notifyListeners();
  }

  Future<void> _grant() async {
    _unlocked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, true);
  }

  /// Debug-only override so the UI is testable without a store account.
  @visibleForTesting
  Future<void> debugUnlock() async {
    await _grant();
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
