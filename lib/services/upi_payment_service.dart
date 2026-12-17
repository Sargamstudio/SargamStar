import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SargamPaymentResult {
  const SargamPaymentResult({
    required this.transactionId,
    required this.receipt,
    required this.productType,
    this.coinsAdded = 0,
    this.vipLevelActivated = 0,
  });
  final String transactionId;
  final String receipt;
  final String productType;
  final int coinsAdded;
  final int vipLevelActivated;
}

class UpiPaymentService {
  UpiPaymentService._();
  static final UpiPaymentService instance = UpiPaymentService._();

  Razorpay? _razorpay;
  Completer<SargamPaymentResult>? _pending;
  String? _transactionId;
  String? _productType;
  bool _disposed = false;

  Future<SargamPaymentResult> buyCoins({
    required int rupees,
    required String userName,
    required String email,
    required String phone,
  }) => _start(productType: 'coins', rupees: rupees,
      userName: userName, email: email, phone: phone);

  Future<SargamPaymentResult> buyVip({
    required int rupees,
    required String userName,
    required String email,
    required String phone,
  }) => _start(productType: 'vip', rupees: rupees,
      userName: userName, email: email, phone: phone);

  Future<SargamPaymentResult> _start({
    required String productType,
    required int rupees,
    required String userName,
    required String email,
    required String phone,
  }) async {
    if (kIsWeb) throw UnsupportedError('Razorpay mobile checkout is available in the Android app.');
    if (_pending != null) throw StateError('A payment is already in progress.');
    final client = Supabase.instance.client;
    if (client.auth.currentSession == null) throw StateError('Please sign in first.');

    final response = await client.functions.invoke('sargam-payment', body: {
      'action': 'create_order',
      'product_type': productType,
      'amount_rupees': rupees,
    });
    final data = Map<String, dynamic>.from(response.data as Map);
    if (response.status < 200 || response.status >= 300 || data['success'] != true) {
      throw StateError(data['error']?.toString() ?? 'Could not create payment order.');
    }

    _transactionId = data['transaction_id'].toString();
    _productType = productType;
    _pending = Completer<SargamPaymentResult>();
    final razorpay = Razorpay();
    _razorpay = razorpay;
    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess);
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onFailure);
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    razorpay.open({
      'key': data['key_id'],
      'amount': data['amount'],
      'currency': 'INR',
      'order_id': data['order_id'],
      'name': 'Sargam Star',
      'description': productType == 'vip' ? 'Sargam Star VIP' : 'Sargam Star Coins',
      'prefill': {'name': userName, 'email': email, 'contact': phone},
      'theme': {'color': '#FF4D7D'},
      'retry': {'enabled': true, 'max_count': 2},
    });
    return _pending!.future;
  }

  Future<void> _onSuccess(PaymentSuccessResponse payment) async {
    final completer = _pending;
    final transactionId = _transactionId;
    if (completer == null || completer.isCompleted || transactionId == null) return;
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'sargam-payment',
        body: {
          'action': 'verify_payment',
          'transaction_id': transactionId,
          'razorpay_order_id': payment.orderId,
          'razorpay_payment_id': payment.paymentId,
          'razorpay_signature': payment.signature,
        },
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      if (response.status < 200 || response.status >= 300 || data['success'] != true) {
        throw StateError(data['error']?.toString() ?? 'Payment verification failed.');
      }
      completer.complete(SargamPaymentResult(
        transactionId: transactionId,
        receipt: data['receipt']?.toString() ?? payment.paymentId ?? '',
        productType: data['product_type']?.toString() ?? _productType ?? '',
        coinsAdded: (data['coins_added'] as num?)?.toInt() ?? 0,
        vipLevelActivated: (data['vip_level_activated'] as num?)?.toInt() ?? 0,
      ));
    } catch (error, stack) {
      debugPrint('Sargam payment verification failed: $error\n$stack');
      if (!completer.isCompleted) completer.completeError(error, stack);
    } finally {
      _reset();
    }
  }

  void _onFailure(PaymentFailureResponse failure) {
    final completer = _pending;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(StateError(failure.message ?? 'Payment cancelled or failed.'));
    }
    _reset();
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    debugPrint('Razorpay external wallet selected: ${response.walletName}');
  }

  void _reset() {
    _razorpay?.clear();
    _razorpay = null;
    _pending = null;
    _transactionId = null;
    _productType = null;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _razorpay?.clear();
    _razorpay = null;
  }
}
