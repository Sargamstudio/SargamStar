import 'package:flutter/material.dart';

/// Classic compact profile badge strip. The blue wealth/diamond badge is
/// intentionally not part of this widget.
class StarMakerBadgeRow extends StatelessWidget {
  const StarMakerBadgeRow({
    super.key,
    required this.level,
    required this.vipLevel,
    required this.vipActive,
    required this.hasFamily,
    required this.familyName,
    this.onLevelTap,
    this.onVipTap,
  });

  final int level;
  final int vipLevel;
  final bool vipActive;
  final bool hasFamily;
  final String? familyName;
  final VoidCallback? onLevelTap;
  final VoidCallback? onVipTap;

  static const double badgeHeight = 18;

  @override
  Widget build(BuildContext context) {
    final family = familyName?.trim() ?? '';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LevelBadge(level: level, onTap: onLevelTap),
        if (vipActive && vipLevel >= 1) ...[
          const SizedBox(width: 6),
          _VipBadge(level: vipLevel.clamp(1, 4), onTap: onVipTap),
        ],
        if (hasFamily && family.isNotEmpty) ...[
          const SizedBox(width: 6),
          _FamilyBadge(name: family),
        ],
      ],
    );
  }
}

class _LevelBadge extends StatelessWidget {
  const _LevelBadge({required this.level, this.onTap});
  final int level;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final value = level.clamp(1, 99);
    final tier = value < 10 ? 0 : value < 20 ? 1 : value < 30 ? 2 :
        value < 40 ? 3 : value < 50 ? 4 : value < 60 ? 5 : 6;
    const gradients = <List<Color>>[
      [Color(0xFF147A48), Color(0xFF43C77A)], // 1–9
      [Color(0xFF145B9D), Color(0xFF55B5F2)], // 10–19
      [Color(0xFF59319B), Color(0xFFAE78EA)], // 20–29
      [Color(0xFF9B286D), Color(0xFFE65CA5)], // 30–39
      [Color(0xFF9D3D24), Color(0xFFFF8950)], // 40–49
      [Color(0xFF795323), Color(0xFFD9B36A)], // 50–59
      [Color(0xFF8A6415), Color(0xFFFFE08A)], // 60+
    ];
    return _BadgeTap(
      onTap: onTap,
      child: Container(
        height: StarMakerBadgeRow.badgeHeight,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradients[tier]),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: Colors.white.withValues(alpha: .72), width: .6),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.stars_rounded, size: 11, color: Colors.white),
          const SizedBox(width: 3),
          Text('$value', style: const TextStyle(
            color: Colors.white, fontSize: 10, height: 1,
            fontWeight: FontWeight.w900,
          )),
        ]),
      ),
    );
  }
}

class _VipBadge extends StatelessWidget {
  const _VipBadge({required this.level, this.onTap});
  final int level;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = switch (level) {
      1 => const [Color(0xFFB51D2E), Color(0xFFFF7657)], // red-orange
      2 => const [Color(0xFF607D9D), Color(0xFFD8E8F5)], // silver-blue
      3 => const [Color(0xFF9B6A12), Color(0xFFFFE08A)], // royal gold
      _ => const [Color(0xFF720D24), Color(0xFFFFC85A)], // crimson-gold
    };
    return _BadgeTap(
      onTap: onTap,
      child: Container(
        height: StarMakerBadgeRow.badgeHeight,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0xFFFFE4A3), width: .7),
          boxShadow: [BoxShadow(color: colors.first.withValues(alpha: .32), blurRadius: 3)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(level == 4 ? Icons.workspace_premium_rounded : Icons.stars_rounded,
            size: 11, color: Colors.white),
          const SizedBox(width: 3),
          Text('VIP $level', style: const TextStyle(
            color: Colors.white, fontSize: 9.5, height: 1,
            fontWeight: FontWeight.w900,
          )),
        ]),
      ),
    );
  }
}

class _FamilyBadge extends StatelessWidget {
  const _FamilyBadge({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) => Container(
    height: StarMakerBadgeRow.badgeHeight,
    constraints: const BoxConstraints(maxWidth: 100),
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF642A9E), Color(0xFFD44B9B)]),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: Colors.white.withValues(alpha: .7), width: .6),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.shield_rounded, size: 10, color: Colors.white),
      const SizedBox(width: 3),
      Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white, fontSize: 9.5, height: 1,
          fontWeight: FontWeight.w800))),
    ]),
  );
}

class _BadgeTap extends StatelessWidget {
  const _BadgeTap({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => onTap == null
      ? child
      : InkWell(onTap: onTap, borderRadius: BorderRadius.circular(9), child: child);
}
