import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RewardedAdCoinService {
  RewardedAdCoinService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  // Google's official Android rewarded test unit. Replace only after creating
  // and configuring the production rewarded unit and its SSV callback in AdMob.
  static const String androidRewardedAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';

  String _newSessionId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  Future<Map<String, dynamic>> loadState() async {
    if (_client.auth.currentUser == null) {
      throw StateError('Please sign in to view ad rewards.');
    }
    final result = await _client.rpc('get_rewarded_ad_state');
    if (result is! Map) throw StateError('Could not load ad reward status.');
    return Map<String, dynamic>.from(result);
  }

  /// Loads and shows exactly one rewarded ad. The local earned callback is
  /// only a UI signal; wallet credit is granted by the verified AdMob SSV
  /// callback on the Supabase server, never by this client callback.
  Future<void> showOneFullRewardedAd({
    required VoidCallback onUserEarnedReward,
  }) async {
    if (kIsWeb) throw UnsupportedError('Rewarded ads are available in the Android app.');
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Please sign in before watching an ad.');

    final sessionId = _newSessionId();
    await _client.from('rewarded_ad_sessions').insert({
      'session_id': sessionId,
      'user_id': user.id,
    });

    final loaded = Completer<RewardedAd>();
    RewardedAd.load(
      adUnitId: androidRewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (!loaded.isCompleted) loaded.complete(ad);
        },
        onAdFailedToLoad: (error) {
          if (!loaded.isCompleted) {
            loaded.completeError(StateError('Ad load failed: ${error.message}'));
          }
        },
      ),
    );

    RewardedAd? ad;
    try {
      ad = await loaded.future.timeout(const Duration(seconds: 35));
      await ad.setServerSideOptions(ServerSideVerificationOptions(
        userId: user.id,
        customData: sessionId,
      ));
      final finished = Completer<void>();
      var earned = false;
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (shownAd) {
          shownAd.dispose();
          if (!finished.isCompleted) finished.complete();
        },
        onAdFailedToShowFullScreenContent: (shownAd, error) {
          shownAd.dispose();
          if (!finished.isCompleted) {
            finished.completeError(StateError('Ad could not be shown: ${error.message}'));
          }
        },
      );
      await ad.show(onUserEarnedReward: (_, __) {
        if (earned) return;
        earned = true;
        onUserEarnedReward();
      });
      await finished.future.timeout(const Duration(minutes: 4));
    } catch (_) {
      ad?.dispose();
      rethrow;
    }
  }
}
