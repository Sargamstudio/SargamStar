import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'noble_fire_effects.dart';

const _honorNames = <String, String>{
  'noble_1': 'Solar Dragon Crest',
  'noble_2': 'Crimson Phoenix Crest',
  'noble_3': 'Celestial Plasma Crest',
  'noble_4': 'Abyssal Sovereign Crest',
};

/// Four persistent profile honor slots backed by the canonical Supabase profile.
class NobleHonorBadges extends StatefulWidget {
  const NobleHonorBadges({
    super.key,
    required this.profileId,
    required this.initialBadges,
    required this.equippedTier,
    required this.isOwner,
  });

  final String profileId;
  final List<dynamic> initialBadges;
  final String equippedTier;
  final bool isOwner;

  @override
  State<NobleHonorBadges> createState() => _NobleHonorBadgesState();
}

class _NobleHonorBadgesState extends State<NobleHonorBadges> {
  late List<String?> _slots;
  late List<String?> _saved;
  List<String> _unlocked = const [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _slots = List<String?>.generate(4, (i) {
      final value = i < widget.initialBadges.length
          ? widget.initialBadges[i]?.toString()
          : null;
      return isNobleTier(value) ? value : null;
    });
    _saved = List<String?>.from(_slots);
    _loadUnlocked();
  }

  Future<void> _loadUnlocked() async {
    final found = <String>{};
    if (isNobleTier(widget.equippedTier)) found.add(widget.equippedTier);
    try {
      final rows = await Supabase.instance.client
          .from('noble_entry_effects')
          .select('effect_code,expires_at')
          .eq('user_id', widget.profileId);
      for (final row in rows) {
        final expiry = DateTime.tryParse(row['expires_at']?.toString() ?? '');
        if (expiry != null && !expiry.isAfter(DateTime.now())) continue;
        final tier = nobleTierForEffectCode(row['effect_code']?.toString());
        if (isNobleTier(tier)) found.add(tier);
      }
    } catch (_) {
      // Existing equipped tier remains selectable if the purchase list is unavailable.
    }
    if (!mounted) return;
    setState(() {
      _unlocked = found.toList()
        ..sort((a, b) => a.compareTo(b));
      _loading = false;
    });
  }

  bool get _dirty {
    for (var i = 0; i < 4; i++) {
      if (_slots[i] != _saved[i]) return true;
    }
    return false;
  }

  Future<void> _chooseSlot(int index) async {
    if (!widget.isOwner || _saving) return;
    final selected = await showModalBottomSheet<String?>(
      context: context,
      backgroundColor: const Color(0xFF21172D),
      isScrollControlled: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 38, height: 4,
              decoration: BoxDecoration(color: Colors.white30,
                borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 15),
            const Text('Choose Honor Badge',
              style: TextStyle(color: Colors.white, fontSize: 16,
                fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            if (_unlocked.isEmpty)
              const Padding(
                padding: EdgeInsets.all(18),
                child: Text('No Noble badge unlocked yet.',
                  style: TextStyle(color: Colors.white70)),
              )
            else
              ..._unlocked.map((tier) => ListTile(
                leading: _HonorCrest(tier: tier, size: 42),
                title: Text(_honorNames[tier]!,
                  style: const TextStyle(color: Colors.white,
                    fontWeight: FontWeight.w700)),
                trailing: const Icon(Icons.chevron_right, color: Colors.white54),
                onTap: () => Navigator.pop(sheetContext, tier),
              )),
            ListTile(
              leading: const Icon(Icons.remove_circle_outline,
                color: Colors.white70),
              title: const Text('Clear this slot',
                style: TextStyle(color: Colors.white70)),
              onTap: () => Navigator.pop(sheetContext, '__clear__'),
            ),
          ]),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _slots[index] = selected == '__clear__' ? null : selected);
  }

  Future<void> _save() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || user.id != widget.profileId || !_dirty || _saving) return;
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.from('profiles').update({
        'profile_honor_badges': _slots,
      }).eq('id', user.id);
      if (!mounted) return;
      setState(() {
        _saved = List<String?>.from(_slots);
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Honor Badges saved permanently')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save Honor Badges: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 22),
      padding: const EdgeInsets.fromLTRB(14, 15, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0xFF171321),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB98B43).withOpacity(.55)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: const [
          Icon(Icons.workspace_premium_rounded,
            color: Color(0xFFFFD77A), size: 19),
          SizedBox(width: 7),
          Text('Honor Badges', style: TextStyle(color: Color(0xFFFFE2A0),
            fontSize: 15, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 14),
        Row(children: List.generate(4, (index) => Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == 3 ? 0 : 7),
            child: InkWell(
              onTap: widget.isOwner ? () => _chooseSlot(index) : null,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 91,
                decoration: BoxDecoration(
                  color: const Color(0xFF282033),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF8C6B43)
                    .withOpacity(.5)),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_slots[index] != null)
                      _HonorCrest(tier: _slots[index]!, size: 47)
                    else
                      const Icon(Icons.add_circle_outline,
                        color: Color(0xFFB9A7C7), size: 29),
                    const SizedBox(height: 5),
                    Text('Slot ${index + 1}',
                      style: const TextStyle(color: Colors.white70,
                        fontSize: 9, fontWeight: FontWeight.w700)),
                  ]),
              ),
            ),
          ),
        ))),
        if (_loading) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(minHeight: 2),
        ],
        if (widget.isOwner && _dirty) ...[
          const SizedBox(height: 13),
          SizedBox(width: double.infinity, height: 42,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD6A747),
                foregroundColor: const Color(0xFF21172D),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              ),
              child: _saving
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save',
                    style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ]),
    );
  }
}

class _HonorCrest extends StatelessWidget {
  const _HonorCrest({required this.tier, required this.size});
  final String tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = nobleTierColors[tier] ?? const [Colors.amber, Colors.deepOrange];
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: colors,
          begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: Colors.white.withOpacity(.8), width: 1.1),
        boxShadow: [BoxShadow(color: colors.first.withOpacity(.45),
          blurRadius: 10, spreadRadius: 1)],
      ),
      child: Stack(alignment: Alignment.center, children: [
        Icon(Icons.shield_rounded, color: Colors.white.withOpacity(.92),
          size: size * .74),
        Icon(Icons.workspace_premium_rounded,
          color: colors.last, size: size * .37),
      ]),
    );
  }
}
