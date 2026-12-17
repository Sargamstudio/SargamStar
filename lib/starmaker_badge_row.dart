import 'package:flutter/material.dart';

/// Classic compact StarMaker-style profile badge strip.
/// Order is fixed: diamond-cut level, always-visible VIP, optional family.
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

  static const double badgeHeight = 17;
  static const double spacing = 5;

  @override
  Widget build(BuildContext context) {
    final family = familyName?.trim() ?? '';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LevelBadge(level: level, onTap: onLevelTap),
        const SizedBox(width: spacing),
        _VipBadge(
          active: vipActive,
          level: vipLevel,
          onTap: onVipTap,
        ),
        if (hasFamily && family.isNotEmpty) ...[
          const SizedBox(width: spacing),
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

  List<Color> _colors(int value) {
    if (value < 10) {
      return const [Color(0xFF4CD964), Color(0xFF28A745)];
    }
    if (value < 20) {
      return const [Color(0xFF5AC8FA), Color(0xFF007AFF)];
    }
    if (value < 30) {
      return const [Color(0xFFAF52DE), Color(0xFF5856D6)];
    }
    if (value < 40) {
      return const [Color(0xFFFFCC00), Color(0xFFFF9500)];
    }
    if (value < 50) {
      return const [Color(0xFFFF5E3A), Color(0xFFC8371A)];
    }
    return const [
      Color(0xFFD9381E),
      Color(0xFFFF007A),
      Color(0xFFFFB800),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final value = level.clamp(1, 99);
    final palette = _colors(value);
    return _BadgeTap(
      onTap: onTap,
      child: SizedBox(
        height: 19,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 9,
              right: 0,
              top: 1,
              child: Container(
                height: 17,
                padding: const EdgeInsets.only(left: 13, right: 7),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: palette,
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(8.5),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .65),
                    width: .65,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: palette.first.withValues(alpha: .32),
                      blurRadius: 3,
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    '$value',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      height: 1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              child: CustomPaint(
                size: const Size(19, 19),
                painter: _DiamondPainter(
                  palette: palette,
                  tier: value < 10 ? 0 :
                      value < 20 ? 1 :
                      value < 30 ? 2 :
                      value < 40 ? 3 :
                      value < 50 ? 4 : 5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiamondPainter extends CustomPainter {
  const _DiamondPainter({required this.palette, required this.tier});
  final List<Color> palette;
  final int tier;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path();

    switch (tier) {
      case 3:
        path
          ..moveTo(w * .12, h * .28)
          ..lineTo(w * .30, h * .10)
          ..lineTo(w * .50, h * .25)
          ..lineTo(w * .70, h * .10)
          ..lineTo(w * .88, h * .28)
          ..lineTo(w * .50, h * .98)
          ..close();
        break;
      case 4:
        path
          ..moveTo(w * .50, h * .02)
          ..lineTo(w * .91, h * .20)
          ..lineTo(w * .88, h * .65)
          ..lineTo(w * .50, h * .98)
          ..lineTo(w * .12, h * .65)
          ..lineTo(w * .09, h * .20)
          ..close();
        break;
      case 5:
        path
          ..moveTo(w * .02, h * .28)
          ..lineTo(w * .20, h * .16)
          ..lineTo(w * .34, h * .02)
          ..lineTo(w * .66, h * .02)
          ..lineTo(w * .80, h * .16)
          ..lineTo(w * .98, h * .28)
          ..lineTo(w * .82, h * .54)
          ..lineTo(w * .50, h * .98)
          ..lineTo(w * .18, h * .54)
          ..close();
        break;
      default:
        path
          ..moveTo(w * .25, h * .08)
          ..lineTo(w * .75, h * .08)
          ..lineTo(w * .98, h * .38)
          ..lineTo(w * .50, h * .96)
          ..lineTo(w * .02, h * .38)
          ..close();
    }

    canvas.drawShadow(path, palette.last.withValues(alpha: .65), 2, true);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: palette,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );

    final center = Offset(w * .5, h * .36);
    final points = [
      Offset(w * .25, h * .08),
      Offset(w * .75, h * .08),
      Offset(w * .98, h * .38),
      Offset(w * .50, h * .96),
      Offset(w * .02, h * .38),
    ];
    final facetPaint = Paint();
    for (var i = 0; i < points.length; i++) {
      final next = points[(i + 1) % points.length];
      final facet = Path()
        ..moveTo(points[i].dx, points[i].dy)
        ..lineTo(next.dx, next.dy)
        ..lineTo(center.dx, center.dy)
        ..close();
      facetPaint.color = i.isEven
          ? Colors.white.withValues(alpha: .48)
          : palette.last.withValues(alpha: .42);
      canvas.drawPath(facet, facetPaint);
    }

    final lines = Paint()
      ..color = Colors.white.withValues(alpha: .88)
      ..strokeWidth = .55
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, lines);
    canvas.drawLine(points[0], points[3], lines);
    canvas.drawLine(points[1], points[3], lines);
    if (tier >= 2) canvas.drawLine(points[4], points[2], lines);
    if (tier == 5) {
      canvas.drawCircle(
        Offset(w * .5, h * .27),
        1.15,
        Paint()..color = Colors.white,
      );
    }
    canvas.drawCircle(
      Offset(w * .37, h * .19),
      1,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _DiamondPainter oldDelegate) =>
      oldDelegate.tier != tier || oldDelegate.palette != palette;
}

class _VipBadge extends StatelessWidget {
  const _VipBadge({
    required this.active,
    required this.level,
    this.onTap,
  });

  final bool active;
  final int level;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final vip = level.clamp(1, 4);
    final colors = !active
        ? [Colors.white.withValues(alpha: .25), Colors.white.withValues(alpha: .18)]
        : vip <= 2
            ? const [Color(0xFFFFE259), Color(0xFFFFA751)]
            : vip == 3
                ? const [Color(0xFFFFD700), Color(0xFFFF6B00)]
                : const [Color(0xFFE8EEF5), Color(0xFFFFD700)];

    final textColor = !active
        ? Colors.white
        : vip <= 2
            ? const Color(0xFF4A2500)
            : vip == 4
                ? const Color(0xFF392B16)
                : Colors.white;

    return _BadgeTap(
      onTap: onTap,
      child: Container(
        height: 17,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(8.5),
          border: Border.all(
            color: active
                ? const Color(0xFFFFE5A3)
                : Colors.white.withValues(alpha: .75),
            width: 1,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: colors.first.withValues(alpha: .30),
                    blurRadius: 3,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size(12, 12),
              painter: _CrownPainter(color: textColor),
            ),
            const SizedBox(width: 3),
            Text(
              active ? 'VIP $vip' : 'VIP',
              style: TextStyle(
                color: textColor,
                fontSize: 9.5,
                height: 1,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * .25)
      ..lineTo(size.width * .22, size.height * .48)
      ..lineTo(size.width * .38, 0)
      ..lineTo(size.width * .55, size.height * .46)
      ..lineTo(size.width * .82, 0)
      ..lineTo(size.width, size.height * .25)
      ..lineTo(size.width * .85, size.height * .83)
      ..lineTo(size.width * .15, size.height * .83)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: .75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .5,
    );
    canvas.drawLine(
      Offset(size.width * .15, size.height * .92),
      Offset(size.width * .85, size.height * .92),
      Paint()..color = color..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FamilyBadge extends StatelessWidget {
  const _FamilyBadge({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final emojiColors = _FamilyEmojiColors.detect(name);
    final palette = emojiColors.isEmpty
        ? const [Color(0xFF2196F3), Color(0xFF1565C0)]
        : emojiColors;
    final hasLeadingEmoji = _FamilyEmojiColors.hasLeadingEmoji(name);

    return Container(
      height: 17,
      constraints: const BoxConstraints(maxWidth: 125),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: palette,
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(8.5),
        border: Border.all(
          color: Colors.white.withValues(alpha: .7),
          width: .7,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!hasLeadingEmoji) ...[
            const Icon(Icons.shield_rounded, size: 10, color: Colors.white),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                height: 1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FamilyEmojiColors {
  static const warm = [
    Color(0xFFFF5722),
    Color(0xFFFF9800),
    Color(0xFFFFC107),
  ];
  static const green = [Color(0xFF4CAF50), Color(0xFF087F5B)];
  static const purple = [Color(0xFF9C27B0), Color(0xFF673AB7)];
  static const amber = [Color(0xFFFFB300), Color(0xFFFF6F00)];

  static List<Color> detect(String text) {
    final colors = <Color>[];
    if (_contains(text, '🔥❤️🌟👑☀️')) colors.addAll(warm);
    if (_contains(text, '🍀🌿🌱🌳')) colors.addAll(green);
    if (_contains(text, '💜🔮🦄💟')) colors.addAll(purple);
    if (_contains(text, '🐝⚡💛🌻')) colors.addAll(amber);
    if (colors.isEmpty) return const [];
    final unique = <Color>[];
    for (final color in colors) {
      if (!unique.contains(color)) unique.add(color);
    }
    return unique.take(5).toList();
  }

  static bool _contains(String text, String symbols) =>
      symbols.runes.any((rune) => text.runes.contains(rune));

  static bool hasLeadingEmoji(String text) {
    if (text.isEmpty) return false;
    final rune = text.runes.first;
    return (rune >= 0x1F300 && rune <= 0x1FAFF) ||
        (rune >= 0x2600 && rune <= 0x27BF);
  }
}

class _BadgeTap extends StatelessWidget {
  const _BadgeTap({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: child,
      );
}
