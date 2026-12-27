import 'package:flutter/services.dart';

class PurchaseResult {
  final bool success;
  final String? productId;
  final String? purchaseToken;
  final bool sandbox;
  final String? error;

  const PurchaseResult({
    required this.success,
    this.productId,
    this.purchaseToken,
    this.sandbox = false,
    this.error,
  });
}

/// Bridges Google Play Billing via MethodChannel('com.todoai.app/billing').
/// Falls back cleanly to a sandbox purchase token when running without
/// Google Play Store (emulator / pre-launch review), so the backend
/// verification endpoint can still be exercised end to end.
class PlayBillingService {
  static const MethodChannel _channel = MethodChannel('com.todoai.app/billing');

  Future<PurchaseResult> purchase(String productId) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'launchBillingFlow',
        {'productId': productId},
      );
      if (result != null && result['purchaseToken'] != null) {
        return PurchaseResult(
          success: true,
          productId: productId,
          purchaseToken: result['purchaseToken'] as String,
          sandbox: result['sandbox'] as bool? ?? false,
        );
      }
      return PurchaseResult(
        success: false,
        error: result?['error'] as String? ?? 'Purchase cancelled',
      );
    } on MissingPluginException {
      // Pre-deployment / local build fallback: generates a sandbox token that
      // the backend only accepts when BILLING_MODE=sandbox.
      return PurchaseResult(
        success: true,
        productId: productId,
        purchaseToken:
            'sandbox_play_${productId}_${DateTime.now().millisecondsSinceEpoch}',
        sandbox: true,
      );
    } on PlatformException catch (e) {
      return PurchaseResult(success: false, error: e.message);
    }
  }

  Future<List<String>> restorePurchases() async {
    try {
      final list =
          await _channel.invokeListMethod<String>('queryActivePurchases');
      return list ?? const [];
    } catch (_) {
      return const [];
    }
  }
}
