import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'star_treasure_profit_engine.dart';

class TreasureHighBettor {
  const TreasureHighBettor({required this.userId, required this.name, required this.coins, required this.rank, this.avatarUrl});
  final String userId, name;
  final int coins, rank;
  final String? avatarUrl;

  factory TreasureHighBettor.fromMap(Map<String, dynamic> row) => TreasureHighBettor(
    userId: row['user_id']?.toString() ?? '',
    name: row['display_name']?.toString() ?? 'Singer',
    coins: (row['bet_coins'] as num?)?.toInt() ?? 0,
    rank: (row['rank_no'] as num?)?.toInt() ?? 0,
    avatarUrl: row['avatar_url']?.toString(),
  );
}

class HighBettorsStripWidget extends StatefulWidget {
  const HighBettorsStripWidget({super.key, required this.client, required this.roundId});
  final SupabaseClient client;
  final String roundId;
  @override
  State<HighBettorsStripWidget> createState() => _HighBettorsStripWidgetState();
}

class _HighBettorsStripWidgetState extends State<HighBettorsStripWidget> {
  late Future<_StripData> _future;
  Timer? _refreshTimer;
  @override
  void initState() {
    super.initState();
    _future = _load();
    _refreshTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) setState(() => _future = _load());
    });
  }
  @override
  void dispose() { _refreshTimer?.cancel(); super.dispose(); }

  @override
  void didUpdateWidget(covariant HighBettorsStripWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roundId != widget.roundId) _future = _load();
  }

  Future<_StripData> _load() async {
    final values = await Future.wait<Object?>([
      widget.client.rpc('star_treasure_round_high_bettors', params: {'p_round_id': widget.roundId}),
      widget.client.rpc('star_treasure_recent_results'),
    ]);
    final bettors = (values[0] as List).map((e) => TreasureHighBettor.fromMap(Map<String, dynamic>.from(e as Map))).toList();
    final history = (values[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    return _StripData(bettors: bettors, history: history);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_StripData>(
    future: _future,
    builder: (context, snapshot) {
      final data = snapshot.data;
      final history = data?.history ?? const <Map<String, dynamic>>[];
      final bettors = data?.bettors ?? const <TreasureHighBettor>[];
      return SizedBox(height: 43, child: Row(children: [
        Expanded(child: Row(children: [
          const Icon(Icons.history_rounded, size: 13, color: Color(0xFFFFD76B)),
          const SizedBox(width: 4),
          ...history.take(7).map((row) {
            final id = row['winning_planet']?.toString();
            final planet = id == null ? null : TreasurePlanet.byId(id);
            return Padding(padding: const EdgeInsets.only(right: 3), child: Container(
              width: 21, height: 21, alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFF34214E), shape: BoxShape.circle, border: Border.all(color: const Color(0x66FFD76B), width: .7)),
              child: Text(planet?.emoji ?? '✦', style: const TextStyle(fontSize: 11)),
            ));
          }),
          if (history.isEmpty) const Text('Recent results', style: TextStyle(color: Colors.white38, fontSize: 9)),
        ])),
        const SizedBox(width: 5),
        InkWell(
          onTap: () => _showLeaderboard(context, bettors),
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .09), borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0x66FFD76B), width: .7)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.emoji_events_rounded, size: 14, color: Color(0xFFFFD76B)),
              const SizedBox(width: 4),
              if (bettors.isEmpty) const Text('Top Bettors', style: TextStyle(color: Colors.white70, fontSize: 9))
              else ...bettors.take(3).map((b) => Padding(padding: const EdgeInsets.only(left: 3), child: _BettorMiniAvatar(bettor: b))),
            ]),
          ),
        ),
      ]));
    },
  );

  void _showLeaderboard(BuildContext context, List<TreasureHighBettor> bettors) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black45,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF21133D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0x66FFD76B))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.emoji_events_rounded, color: Color(0xFFFFD76B)),
              SizedBox(width: 7),
              Text('TOP HIGH BETTORS', style: TextStyle(color: Color(0xFFFFE6A0), fontWeight: FontWeight.w900)),
            ]),
            const SizedBox(height: 14),
            if (bettors.isEmpty)
              const Padding(padding: EdgeInsets.all(14), child: Text('No bets in this round yet.', style: TextStyle(color: Colors.white70)))
            else
              ...bettors.map((b) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  _BettorMiniAvatar(bettor: b, size: 34, showAmount: false),
                  const SizedBox(width: 10),
                  Expanded(child: Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                  Text('${b.coins} 🪙', style: const TextStyle(color: Color(0xFFFFD76B), fontWeight: FontWeight.w800)),
                ]),
              )),
            const SizedBox(height: 8),
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
          ]),
        ),
      ),
    );
  }
}

class _BettorMiniAvatar extends StatelessWidget {
  const _BettorMiniAvatar({required this.bettor, this.size = 26, this.showAmount = true});
  final TreasureHighBettor bettor;
  final double size;
  final bool showAmount;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    SizedBox(width: size + 7, height: size + 7, child: Stack(clipBehavior: Clip.none, children: [
      Positioned(left: 2, top: 2, child: Container(
        width: size, height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFFD76B), width: 1.2),
          image: bettor.avatarUrl != null && bettor.avatarUrl!.startsWith('http')
              ? DecorationImage(image: NetworkImage(bettor.avatarUrl!), fit: BoxFit.cover) : null,
          color: const Color(0xFF59436F),
        ),
        child: bettor.avatarUrl == null || !bettor.avatarUrl!.startsWith('http')
            ? const Icon(Icons.person, color: Colors.white70, size: 16) : null,
      )),
      Positioned(right: -1, bottom: -1, child: Container(
        width: 13, height: 13, alignment: Alignment.center,
        decoration: const BoxDecoration(color: Color(0xFFFFD76B), shape: BoxShape.circle),
        child: Text('${bettor.rank}', style: const TextStyle(color: Color(0xFF28143F), fontSize: 8, fontWeight: FontWeight.w900)),
      )),
    ])),
    if (showAmount) Text(_compact(bettor.coins), style: const TextStyle(color: Color(0xFFFFE6A0), fontSize: 8, fontWeight: FontWeight.w800)),
  ]);

  String _compact(int value) => value >= 1000 ? '${(value / 1000).toStringAsFixed(1)}k' : '$value';
}

class _StripData {
  const _StripData({required this.bettors, required this.history});
  final List<TreasureHighBettor> bettors;
  final List<Map<String, dynamic>> history;
}
