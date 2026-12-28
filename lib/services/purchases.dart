import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'storage.dart';

/// The one thing sold for money: no more ads between games. Create a one-time
/// product with this id in Play Console, or the shop cannot offer it.
const String kRemoveAds = 'remove_ads';

/// What the game needs from a store. This one sells nothing, which is what
/// tests and unsupported platforms get.
class Purchases {
  static Purchases instance = Purchases();

  /// The store's price text, or null while it cannot be bought.
  final ValueNotifier<String?> price = ValueNotifier(null);

  /// Counts up when something was bought or restored, so screens redraw.
  final ValueNotifier<int> changes = ValueNotifier(0);

  Future<void> init(Storage storage) async {}

  Future<void> buyRemoveAds() async {}

  /// Asks the store for what this account already owns.
  Future<void> restore() async {}
}

/// Google Play Billing.
class StorePurchases extends Purchases {
  StreamSubscription<List<PurchaseDetails>>? _updates;
  ProductDetails? _product;
  Storage? _storage;

  InAppPurchase get _store => InAppPurchase.instance;

  @override
  Future<void> init(Storage storage) async {
    _storage = storage;
    // Listen first: unfinished purchases arrive as soon as we connect.
    _updates ??= _store.purchaseStream.listen(
      _handle,
      onError: (Object error) => debugPrint('Purchases: $error'),
    );
    if (!await _store.isAvailable()) return;
    final found = await _store.queryProductDetails({kRemoveAds});
    if (found.productDetails.isNotEmpty) {
      _product = found.productDetails.first;
      price.value = _product!.price;
    }
    await restore();
  }

  Future<void> _handle(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      final paid = purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored;
      if (paid && purchase.productID == kRemoveAds) {
        await _storage?.setAdsRemoved();
        changes.value++;
      }
      // Google refunds purchases that are never completed.
      if (purchase.pendingCompletePurchase) {
        await _store.completePurchase(purchase);
      }
    }
  }

  @override
  Future<void> buyRemoveAds() async {
    final product = _product;
    if (product == null) return;
    try {
      await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
    } catch (error) {
      debugPrint('Purchase: $error');
    }
  }

  @override
  Future<void> restore() async {
    try {
      await _store.restorePurchases();
    } catch (error) {
      debugPrint('Restore: $error');
    }
  }
}
