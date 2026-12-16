import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'congrats_reward_dialog.dart';
import 'services/daily_checkin_service.dart';
import 'services/rewarded_ad_coin_service.dart';

class DailyTaskScreen extends StatefulWidget {
  const DailyTaskScreen({super.key});

  @override
  State<DailyTaskScreen> createState() => _DailyTaskScreenState();
}

class _DailyTaskScreenState extends State<DailyTaskScreen> {
  static const Color _gold = Color(0xFFFFC247);
  static const Color _deepGold = Color(0xFF9B6416);
  static const Color _pink = Color(0xFFFF4F91);
  static const List<int> _dailyRewards = [50, 80, 100, 120, 150, 200, 300];

  final DailyCheckinService _checkin = DailyCheckinService();
  final RewardedAdCoinService _ads = RewardedAdCoinService();
  Map<String, dynamic> _checkinState = {};
  Map<String, dynamic> _adState = {};
  int _pendingEarnedAds = 0;
  bool _loading = true;
  bool _claiming = false;
  bool _showingAd = false;
  String? _error;

  int _intValue(Map<String, dynamic> map, String key) =>
      (map[key] as num?)?.toInt() ?? 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final values = await Future.wait([_checkin.loadState(), _ads.loadState()]);
      if (!mounted) return;
      final previousClaims = _intValue(_adState, 'claims_today');
      final nextAdState = values[1];
      final nextClaims = _intValue(nextAdState, 'claims_today');
      final gotNewReward = _adState.isNotEmpty && nextClaims > previousClaims;
      final silverAwarded = _intValue(nextAdState, 'last_silver_awarded');
      final goldAwarded = _intValue(nextAdState, 'last_gold_awarded');
      setState(() {
        _checkinState = values[0];
        _adState = nextAdState;
        final serverAds = _intValue(_adState, 'ads_completed');
        _pendingEarnedAds = gotNewReward
            ? 0
            : (_pendingEarnedAds - serverAds).clamp(0, 2).toInt();
        _loading = false;
      });
      if (gotNewReward && mounted) {
        await CongratsRewardDialog.show(
          context,
          silverCoins: silverAwarded,
          goldCoins: goldAwarded,
          subtitle: 'Two rewarded ads verified successfully.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  Future<void> _claimCheckin() async {
    if (_claiming) return;
    setState(() => _claiming = true);
    try {
      final result = await _checkin.claimToday();
      if (!mounted) return;
      setState(() => _checkinState = {..._checkinState, ...result});
      await CongratsRewardDialog.show(
        context,
        silverCoins: _intValue(result, 'silver_awarded'),
        goldCoins: 0,
        subtitle: _intValue(result, 'streak_day') == 7
            ? '7-day streak completed! Mystery gift unlocked.'
            : 'Day ${_intValue(result, 'streak_day')} check-in reward',
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      _notice(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  Future<void> _watchAd() async {
    if (_showingAd || _loading) return;
    final claims = _intValue(_adState, 'claims_today');
    if (claims >= 5) {
      _notice('Aaj ke 5 reward claims complete ho chuke hain. Kal phir try karein.');
      return;
    }
    setState(() => _showingAd = true);
    try {
      await _ads.showOneFullRewardedAd(onUserEarnedReward: () {
        if (!mounted) return;
        setState(() => _pendingEarnedAds = (_pendingEarnedAds + 1).clamp(0, 2).toInt());
        _notice('Ad completed. Reward server verification is in progress.');
        unawaited(Future<void>.delayed(const Duration(seconds: 4), _refresh));
      });
      await Future<void>.delayed(const Duration(seconds: 2));
      await _refresh();
    } catch (e) {
      if (mounted) _notice(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _showingAd = false);
    }
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawStreak = _intValue(_checkinState, 'streak_day');
    final checked = _checkinState['checked_in_today'] == true;
    final lastDate = _checkinState['last_checkin_date']?.toString();
    final todayDate = _checkinState['today_ist']?.toString();
    final yesterdayDate = todayDate == null
        ? null
        : DateTime.tryParse(todayDate)?.subtract(const Duration(days: 1))
            .toIso8601String().substring(0, 10);
    final streak = checked || (lastDate != null && lastDate == yesterdayDate)
        ? rawStreak
        : 0;
    final silver = _intValue(_checkinState, 'silver_balance');
    final adClaims = _intValue(_adState, 'claims_today');
    final serverAds = _intValue(_adState, 'ads_completed');
    final displayedAds = (serverAds + _pendingEarnedAds).clamp(0, 2).toInt();
    final capReached = adClaims >= 5;
    final waitingForVerification = displayedAds >= 2 && serverAds < 2 && !capReached;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F0),
      appBar: AppBar(
        title: const Text('Daily Rewards',
            style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF342719))),
        backgroundColor: const Color(0xFFFFF9F0),
        foregroundColor: const Color(0xFF342719),
        elevation: 0,
        actions: [
          IconButton(onPressed: _loading ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh rewards'),
        ],
      ),
      body: _loading && _checkinState.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  _walletCard(silver),
                  const SizedBox(height: 16),
                  _checkinCard(streak, checked),
                  const SizedBox(height: 16),
                  _adCard(displayedAds, adClaims, capReached, waitingForVerification),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'Rewards are credited only after the server confirms the check-in or the verified AdMob reward callback.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: Color(0xFF9A8D7C)),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _walletCard(int silver) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: const LinearGradient(
        colors: [Color(0xFFFFD982), Color(0xFFFFB84D)],
        begin: Alignment.topLeft, end: Alignment.bottomRight,
      ),
      boxShadow: const [BoxShadow(color: Color(0x33D88A23), blurRadius: 16, offset: Offset(0, 7))],
    ),
    child: Row(children: [
      const CircleAvatar(backgroundColor: Color(0xFFFFF2D2), radius: 25,
          child: Icon(Icons.account_balance_wallet_rounded, color: _deepGold, size: 27)),
      const SizedBox(width: 12),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('YOUR SILVER COINS', style: TextStyle(fontSize: 10, letterSpacing: 1.1,
            color: _deepGold, fontWeight: FontWeight.w800)),
        SizedBox(height: 3),
        Text('Coin Balance', style: TextStyle(fontSize: 17, color: Color(0xFF5E3B13),
            fontWeight: FontWeight.w900)),
      ])),
      Text(silver.toString(), style: const TextStyle(fontSize: 25, color: Color(0xFF5E3B13),
          fontWeight: FontWeight.w900)),
    ]),
  );

  Widget _checkinCard(int streak, bool checked) => Container(
    padding: const EdgeInsets.fromLTRB(15, 16, 15, 15),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(21),
      border: Border.all(color: const Color(0xFFFFE0A5)),
      boxShadow: const [BoxShadow(color: Color(0x12A66B1A), blurRadius: 14, offset: Offset(0, 5))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.calendar_month_rounded, color: _deepGold, size: 23),
        const SizedBox(width: 8),
        const Expanded(child: Text('7-Day Daily Check-in',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF3B2D1C)))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: const Color(0xFFFFF2D5), borderRadius: BorderRadius.circular(20)),
          child: Text('Streak $streak/7', style: const TextStyle(color: _deepGold,
              fontSize: 11, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 15),
      Row(children: List.generate(7, (index) {
        final day = index + 1;
        final isClaimed = checked ? day <= streak : (streak >= 7 ? day >= 2 : day < streak);
        final isCurrent = !checked && day == (streak == 0 ? 1 : (streak >= 7 ? 1 : streak + 1));
        return Expanded(child: Padding(
          padding: EdgeInsets.only(right: index == 6 ? 0 : 5),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            decoration: BoxDecoration(
              color: isClaimed ? const Color(0xFFE8F7EC) :
                  isCurrent ? const Color(0xFFFFF0C7) : const Color(0xFFFFFAF1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isClaimed ? const Color(0xFF79C58C) :
                  isCurrent ? _gold : const Color(0xFFF1E5D3), width: isCurrent ? 2 : 1),
              boxShadow: isCurrent ? const [BoxShadow(color: Color(0x55FFC247), blurRadius: 10)] : null,
            ),
            child: Column(children: [
              Text('D$day', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900,
                  color: isClaimed ? const Color(0xFF36804C) : _deepGold)),
              const SizedBox(height: 5),
              Icon(isClaimed ? Icons.check_circle_rounded :
                  day == 7 ? Icons.card_giftcard_rounded : Icons.monetization_on_rounded,
                  size: 19, color: isClaimed ? const Color(0xFF45A65E) : _deepGold),
              const SizedBox(height: 5),
              Text(day == 7 ? '+300' : '+${_dailyRewards[index]}',
                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: _deepGold)),
            ]),
          ),
        ));
      })),
      const SizedBox(height: 12),
      Text('Day 7: Mystery Gift +300 Silver Coins',
          style: TextStyle(fontSize: 11, color: _deepGold, fontWeight: FontWeight.w700)),
      const SizedBox(height: 13),
      SizedBox(width: double.infinity, height: 47,
        child: FilledButton(
          onPressed: checked || _claiming ? null : _claimCheckin,
          style: FilledButton.styleFrom(
            backgroundColor: checked ? const Color(0xFFE5E5E5) : const Color(0xFFFFB52E),
            foregroundColor: checked ? const Color(0xFF777777) : const Color(0xFF59370C),
            disabledBackgroundColor: checked ? const Color(0xFFE5E5E5) : const Color(0xFFFFDFA0),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
          child: _claiming ? const SizedBox(width: 19, height: 19,
              child: CircularProgressIndicator(strokeWidth: 2))
              : Text(checked ? '✓  Checked in' : 'CHECK IN NOW',
                  style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .8)),
        ),
      ),
    ]),
  );

  Widget _adCard(int ads, int claims, bool capReached, bool verifying) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF2C203C),
      borderRadius: BorderRadius.circular(21),
      gradient: const LinearGradient(colors: [Color(0xFF38284B), Color(0xFF201A32)],
          begin: Alignment.topLeft, end: Alignment.bottomRight),
      boxShadow: const [BoxShadow(color: Color(0x33271A3B), blurRadius: 15, offset: Offset(0, 7))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 42, height: 42, decoration: const BoxDecoration(
            color: Color(0x44FFC247), shape: BoxShape.circle),
            child: const Icon(Icons.play_circle_fill_rounded, color: _gold, size: 28)),
        const SizedBox(width: 10),
        const Expanded(child: Text('Watch 2 Full Ads for Lucky Coins',
            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 13),
      Row(children: List.generate(2, (index) => Expanded(child: Container(
        margin: EdgeInsets.only(right: index == 0 ? 8 : 0),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: index < ads ? const Color(0xFF245B45) : const Color(0xFF493A59),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: index < ads ? const Color(0xFF69D49A) : const Color(0xFF74627F)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(index < ads ? Icons.check_circle : Icons.play_circle_outline,
              color: index < ads ? const Color(0xFF8CF0B5) : _gold, size: 18),
          const SizedBox(width: 6),
          Text('Ad ${index + 1}', style: const TextStyle(color: Colors.white,
              fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
      )))),
      const SizedBox(height: 10),
      Text('$ads / 2 completed  •  Daily rewards: $claims / 5',
          style: const TextStyle(color: Color(0xFFE6D9F0), fontSize: 11, fontWeight: FontWeight.w700)),
      const SizedBox(height: 11),
      const Text('80% chance: +200 Silver  •  20% chance: +1 or +2 Gold',
          style: TextStyle(color: Color(0xFFFFD98C), fontSize: 10, fontWeight: FontWeight.w700)),
      const SizedBox(height: 14),
      SizedBox(width: double.infinity, height: 46,
        child: FilledButton.icon(
          onPressed: kIsWeb || _showingAd || capReached || verifying ? null : _watchAd,
          style: FilledButton.styleFrom(
            backgroundColor: _pink,
            disabledBackgroundColor: const Color(0xFF665B6B),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
          icon: _showingAd ? const SizedBox(width: 17, height: 17,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.play_arrow_rounded),
          label: Text(kIsWeb ? 'Available in Android app' :
              capReached ? 'Daily limit reached' :
              verifying ? 'Verifying reward...' :
              _showingAd ? 'Opening ad...' : 'WATCH REWARDED AD',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
        ),
      ),
      if (verifying) ...[
        const SizedBox(height: 8),
        const Text('Ad completed. Waiting for secure AdMob server verification. Tap refresh after a moment.',
            style: TextStyle(color: Color(0xFFE6D9F0), fontSize: 10)),
      ],
    ]),
  );
}
