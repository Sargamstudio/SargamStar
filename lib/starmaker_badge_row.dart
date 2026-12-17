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
    // Every level gets its own hue, while the metallic rim and glow keep the
    // compact circular medal visually consistent with the classic profile.
    final hue = ((value - 1) * 137.508) % 360;
    final base = HSLColor.fromAHSL(1, hue, .78, .39).toColor();
    final bright = HSLColor.fromAHSL(1, hue, .88, .66).toColor();
    final deep = HSLColor.fromAHSL(1, hue, .82, .24).toColor();

    return _BadgeTap(
      onTap: onTap,
      child: Container(
        width: 25,
        height: 25,
        padding: const EdgeInsets.all(1.4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF4C8), Color(0xFFB78B37), Color(0xFFFFE9A0)],
          ),
          boxShadow: [
            BoxShadow(color: base.withValues(alpha: .42), blurRadius: 4, spreadRadius: .3),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [bright, base, deep],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: .9), width: .7),
          ),
          child: Center(
            child: Text(
              '$value',
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                height: 1,
                fontWeight: FontWeight.w900,
                shadows: [Shadow(color: Colors.black45, blurRadius: 2, offset: Offset(0, 1))],
              ),
            ),
          ),
        ),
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
