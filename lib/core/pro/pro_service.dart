import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/app_state.dart';
import '../app_links.dart';
import 'pro_config.dart';

/// StoreKit / Play Billing bridge for the monthly Pro subscription.
///
/// Entitlement is cached locally in [AppSettings.proActive]. The purchase
/// stream updates it and `restorePurchases` is attempted on launch, so a
/// reinstall can recover an active subscription.
class ProService extends ChangeNotifier {
  ProService._();
  static final instance = ProService._();

  static const monthlyId = 'sshlink_pro_monthly';
  static const yearlyId = 'sshlink_pro_yearly';
  static const monthlyFallback = proMonthlyFallback;
  static const yearlyFallback = proYearlyFallback;

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  AppState? _app;

  List<ProductDetails> products = const [];
  bool loading = false;
  bool initialized = false;
  String? error;

  Future<void> init(AppState app) async {
    _app = app;
    if (initialized) return;
    initialized = true;
    try {
      _subscription = _iap.purchaseStream.listen(
        _onPurchases,
        onError: (Object error) {
          this.error = '$error';
          notifyListeners();
        },
      );
    } catch (_) {
      // The store plugin is not available on this platform.
    }
    await loadProducts();
    unawaited(restore(silent: true));
  }

  Future<void> loadProducts() async {
    loading = true;
    notifyListeners();
    try {
      if (!await _iap.isAvailable()) {
        error = 'The store is not available on this device.';
        products = const [];
        return;
      }
      final response = await _iap.queryProductDetails({monthlyId, yearlyId});
      products = response.productDetails;
      error = response.error?.message;
    } catch (error) {
      this.error = '$error';
      products = const [];
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  ProductDetails? productFor(String id) {
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  Future<void> buy(ProductDetails product) async {
    try {
      await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
    } catch (error) {
      this.error = '$error';
      notifyListeners();
    }
  }

  Future<void> restore({bool silent = false}) async {
    try {
      await _iap.restorePurchases();
    } catch (error) {
      if (!silent) {
        this.error = '$error';
        notifyListeners();
      }
    }
  }

  void _onPurchases(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        if (purchase.productID == monthlyId || purchase.productID == yearlyId) {
          _app?.setProActive(true, plan: purchase.productID);
        }
      } else if (purchase.status == PurchaseStatus.error) {
        error = purchase.error?.message ?? 'The purchase did not complete.';
        notifyListeners();
      }
      if (purchase.pendingCompletePurchase) {
        unawaited(_iap.completePurchase(purchase));
      }
    }
  }

  Future<void> manageSubscription() async {
    await launchUrl(Uri.parse(AppLinks.manageSubscriptions), mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
