class CoinPaymentService {
  bool get isSupported => false;
  Future<void> startRecharge(int rupees) async {
    throw UnsupportedError('Coin recharge is available in the Android app. Web checkout is not enabled.');
  }
  void dispose() {}
}