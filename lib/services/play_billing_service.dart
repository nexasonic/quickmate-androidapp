import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../models/subscription_models.dart';

/// Abstraction around [InAppPurchase] so [SubscriptionsScreen] can be tested
/// deterministically without native Google Play Billing channels.
abstract class PlayBillingClient {
  Stream<List<PurchaseDetails>> get purchaseStream;

  Future<bool> isAvailable();

  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers);

  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam});

  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  });

  Future<void> completePurchase(PurchaseDetails purchase);

  Future<void> restorePurchases({String? applicationUserName});
}

class _InAppPurchasePlayBillingClient implements PlayBillingClient {
  bool get _supportsStore => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  InAppPurchase get _iap => InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream {
    if (!_supportsStore) return const Stream<List<PurchaseDetails>>.empty();
    try {
      return _iap.purchaseStream;
    } catch (_) {
      return const Stream<List<PurchaseDetails>>.empty();
    }
  }

  @override
  Future<bool> isAvailable() async {
    if (!_supportsStore) return false;
    try {
      return await _iap.isAvailable().timeout(
        const Duration(seconds: 4),
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) {
    if (!_supportsStore) {
      return Future.value(ProductDetailsResponse(productDetails: const [], notFoundIDs: identifiers.toList()));
    }
    return _iap.queryProductDetails(identifiers);
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) {
    if (!_supportsStore) return Future.value(false);
    return _iap.buyNonConsumable(purchaseParam: purchaseParam);
  }

  @override
  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  }) {
    if (!_supportsStore) return Future.value(false);
    return _iap.buyConsumable(
      purchaseParam: purchaseParam,
      autoConsume: autoConsume,
    );
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) {
    if (!_supportsStore) return Future.value();
    return _iap.completePurchase(purchase);
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) {
    if (!_supportsStore) return Future.value();
    return _iap.restorePurchases(applicationUserName: applicationUserName);
  }
}

class PlayBillingService {
  @visibleForTesting
  static PlayBillingClient? testClientOverride;

  static PlayBillingClient get client =>
      testClientOverride ?? _InAppPurchasePlayBillingClient();

  @visibleForTesting
  static void resetForTest() {
    testClientOverride = null;
  }

  /// Resolves the matching store [ProductDetails] for a backend [SubscriptionPlanItem],
  /// matching `googlePlayBasePlanId` when multiple subscription base plans/offers exist.
  static ProductDetails? resolveProductForPlan(
    List<ProductDetails> storeProducts,
    SubscriptionPlanItem plan,
  ) {
    final targetProductId = plan.googlePlayProductId?.trim() ?? '';
    if (targetProductId.isEmpty) return null;

    final matches = storeProducts.where((p) => p.id == targetProductId).toList();
    if (matches.isEmpty) return null;

    final targetBasePlanId = plan.googlePlayBasePlanId?.trim() ?? '';
    if (targetBasePlanId.isNotEmpty) {
      ProductDetails? fallbackBaseMatch;
      for (final item in matches) {
        if (item is GooglePlayProductDetails && item.subscriptionIndex != null) {
          final offers = item.productDetails.subscriptionOfferDetails;
          if (offers != null && item.subscriptionIndex! < offers.length) {
            final offer = offers[item.subscriptionIndex!];
            if (offer.basePlanId == targetBasePlanId) {
              if (offer.offerId == null) {
                return item;
              }
              fallbackBaseMatch ??= item;
            }
          }
        }
      }
      if (fallbackBaseMatch != null) return fallbackBaseMatch;
    }

    return matches.first;
  }

  static PurchaseParam buildPurchaseParam({
    required ProductDetails productDetails,
    String? applicationUserName,
  }) {
    if (productDetails is GooglePlayProductDetails &&
        productDetails.offerToken != null &&
        productDetails.offerToken!.isNotEmpty) {
      return GooglePlayPurchaseParam(
        productDetails: productDetails,
        offerToken: productDetails.offerToken,
        applicationUserName: applicationUserName,
      );
    }

    return PurchaseParam(
      productDetails: productDetails,
      applicationUserName: applicationUserName,
    );
  }
}
