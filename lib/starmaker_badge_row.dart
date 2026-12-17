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
    final hue = ((value - 1) * 137.508) % 360;
    final base = HSLColor.fromAHSL(1, hue, .78, .39).toColor();
    final bright = HSLColor.fromAHSL(1, hue, .90, .70).toColor();
    final deep = HSLColor.fromAHSL(1, hue, .84, .22).toColor();

    return _BadgeTap(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 17,
            height: 17,
            child: CustomPaint(
              painter: _DiamondCutLevelPainter(
                bright: bright,
                base: base,
                deep: deep,
              ),
            ),
          ),
          const SizedBox(width: 3),
          Text(
            '$value',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              height: 1,
              fontWeight: FontWeight.w900,
              shadows: [Shadow(color: Colors.black54, blurRadius: 2)],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiamondCutLevelPainter extends CustomPainter {
  const _DiamondCutLevelPainter({
    required this.bright,
    required this.base,
    required this.deep,
  });

  final Color bright;
  final Color base;
  final Color deep;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * .28, h * .04)
      ..lineTo(w * .72, h * .04)
      ..lineTo(w * .98, h * .30)
      ..lineTo(w * .50, h * .98)
      ..lineTo(w * .02, h * .30)
      ..close();

    canvas.drawShadow(path, deep.withValues(alpha: .8), 2, true);
    canvas.drawPath(path, Paint()..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [bright, base, deep],
    ).createShader(Offset.zero & size));

    final facetPaint = Paint()..style = PaintingStyle.fill;
    facetPaint.color = Colors.white.withValues(alpha: .62);
    canvas.drawPath(
      Path()
        ..moveTo(w * .28, h * .04)
        ..lineTo(w * .50, h * .30)
        ..lineTo(w * .02, h * .30)
        ..close(),
      facetPaint,
    );
    facetPaint.color = bright.withValues(alpha: .9);
    canvas.drawPath(
      Path()
        ..moveTo(w * .28, h * .04)
        ..lineTo(w * .72, h * .04)
        ..lineTo(w * .50, h * .30)
        ..close(),
      facetPaint,
    );
    facetPaint.color = deep.withValues(alpha: .65);
    canvas.drawPath(
      Path()
        ..moveTo(w * .72, h * .04)
        ..lineTo(w * .98, h * .30)
        ..lineTo(w * .50, h * .30)
        ..close(),
      facetPaint,
    );
    facetPaint.color = base.withValues(alpha: .85);
    canvas.drawPath(
      Path()
        ..moveTo(w * .02, h * .30)
        ..lineTo(w * .50, h * .30)
        ..lineTo(w * .50, h * .98)
        ..close(),
      facetPaint,
    );
    facetPaint.color = deep.withValues(alpha: .9);
    canvas.drawPath(
      Path()
        ..moveTo(w * .50, h * .30)
        ..lineTo(w * .98, h * .30)
        ..lineTo(w * .50, h * .98)
        ..close(),
      facetPaint,
    );
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .65
      ..color = Colors.white.withValues(alpha: .85));
  }

  @override
  bool shouldRepaint(covariant _DiamondCutLevelPainter oldDelegate) =>
      oldDelegate.bright != bright ||
      oldDelegate.base != base ||
      oldDelegate.deep != deep;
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
