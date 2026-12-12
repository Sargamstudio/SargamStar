import 'dart:async';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CoinPaymentService {
  Razorpay? _razorpay;
  Completer<void>? _completion;
  bool _busy = false;
  bool get isSupported => true;

  Future<void> startRecharge(int rupees) async {
    if (_busy) throw StateError('A payment is already in progress.');
    if (rupees < 10 || rupees > 5000) {
      throw const FormatException('Recharge must be between ₹10 and ₹5,000.');
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw StateError('Please sign in before recharging.');

    _busy = true;
    final completer = Completer<void>();
    _completion = completer;
    final razorpay = Razorpay();
    _razorpay = razorpay;
    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);

    try {
      final response = await Supabase.instance.client.functions.invoke(
        'sargam-recharge',
        body: {'action': 'create_order', 'amount_rupees': rupees},
      );
      if (response.status != 200 || response.data is! Map) {
        final data = response.data;
        throw StateError(data is Map
            ? (data['error']?.toString() ?? 'Could not create payment order.')
            : 'Could not create payment order.');
      }
      final order = Map<String, dynamic>.from(response.data as Map);
      final key = order['key_id']?.toString() ?? '';
      final orderId = order['order_id']?.toString() ?? '';
      final transactionId = order['transaction_id']?.toString() ?? '';
      final amount = (order['amount'] as num?)?.toInt() ?? 0;
      if (key.isEmpty || orderId.isEmpty || transactionId.isEmpty || amount <= 0) {
        throw StateError('Payment server returned incomplete order details.');
      }
      razorpay.open({
        'key': key,
        'order_id': orderId,
        'amount': amount,
        'currency': 'INR',
        'name': 'SargamStar',
        'description': '$rupees coins recharge',
        'prefill': {
          if ((user.email ?? '').isNotEmpty) 'email': user.email,
          if ((user.phone ?? '').isNotEmpty) 'contact': user.phone,
        },
        'theme': {'color': '#FF4D7D'},
      });
      _pendingTransactionId = transactionId;
      _pendingOrderId = orderId;
      await completer.future;
    } catch (_) {
      _cleanup();
      rethrow;
    }
  }

  String? _pendingTransactionId;
  String? _pendingOrderId;

  Future<void> _onPaymentSuccess(PaymentSuccessResponse response) async {
    try {
      final transactionId = _pendingTransactionId;
      final orderId = _pendingOrderId;
      final paymentId = response.paymentId;
      final signature = response.signature;
      if (transactionId == null || orderId == null || paymentId == null || signature == null) {
        throw StateError('Payment response is incomplete. Contact support with your payment receipt.');
      }
      final result = await Supabase.instance.client.functions.invoke(
        'sargam-recharge',
        body: {
          'action': 'verify_payment',
          'transaction_id': transactionId,
          'razorpay_order_id': orderId,
          'razorpay_payment_id': paymentId,
          'razorpay_signature': signature,
        },
      );
      if (result.status != 200 || result.data is! Map || result.data['success'] != true) {
        final data = result.data;
        throw StateError(data is Map
            ? (data['error']?.toString() ?? 'Payment verification failed.')
            : 'Payment verification failed.');
      }
      if (!(_completion?.isCompleted ?? true)) _completion!.complete();
    } catch (error) {
      if (!(_completion?.isCompleted ?? true)) _completion!.completeError(error);
    } finally {
      _cleanup();
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    final message = response.message?.trim().isNotEmpty == true
        ? response.message!.trim()
        : 'Payment was not completed. No coins were added.';
    if (!(_completion?.isCompleted ?? true)) {
      _completion!.completeError(StateError(message));
    }
    _cleanup();
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    // The payment SDK will report final success or failure through its main callbacks.
  }

  void _cleanup() {
    _razorpay?.clear();
    _razorpay = null;
    _completion = null;
    _pendingTransactionId = null;
    _pendingOrderId = null;
    _busy = false;
  }

  void dispose() => _cleanup();
}