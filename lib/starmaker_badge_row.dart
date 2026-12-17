import 'package:flutter/material.dart';

/// Classic compact StarMaker-style profile badge strip.
/// Order is fixed: diamond-cut level, always-visible VIP, optional family.
class StarMakerClassicBadgeRow extends StatelessWidget {
  const StarMakerClassicBadgeRow({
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
  static const double spacing = 6;

  @override
  Widget build(BuildContext context) {
    final family = familyName?.trim() ?? '';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StarMakerLevelBadge(level: level, onTap: onLevelTap),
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

class StarMakerLevelBadge extends StatelessWidget {
  const StarMakerLevelBadge({super.key, required this.level, this.onTap});
  final int level;
  final VoidCallback? onTap;

  List<Color> _colors(int value) {
    if (value < 10) {
      return const [Color(0xFF19B86B), Color(0xFF0D8A6A)];
    }
    if (value < 20) {
      return const [Color(0xFF2B7FFF), Color(0xFF1A4FD6)];
    }
    if (value < 30) {
      return const [Color(0xFF8A3FFC), Color(0xFF5E17EB)];
    }
    if (value < 40) {
      return const [Color(0xFFE62E8A), Color(0xFFB51763)];
    }
    if (value < 50) {
      return const [Color(0xFFF25C2A), Color(0xFFC93416)];
    }
    if (value < 60) {
      return const [Color(0xFFC46A3E), Color(0xFF8F4222)];
    }
    return const [Color(0xFFF5B82E), Color(0xFFC7820A)];
  }

  @override
  Widget build(BuildContext context) {
    final value = level.clamp(1, 99);
    final palette = _colors(value);
    return _BadgeTap(
      onTap: onTap,
      child: Container(
        height: 18,
        padding: const EdgeInsets.only(left: 4, right: 7),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: palette,
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: Colors.white.withValues(alpha: .55),
            width: .55,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 13,
              height: 13,
              child: CustomPaint(
                painter: _MiniFacetedDiamondPainter(),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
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


/// Tiny faceted crystal used by the classic level pill (never a star glyph).
class _MiniFacetedDiamondPainter extends CustomPainter {
  const _MiniFacetedDiamondPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outline = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..strokeJoin = StrokeJoin.round;

    final silhouette = Path()
      ..moveTo(w * .18, h * .25)
      ..lineTo(w * .36, h * .08)
      ..lineTo(w * .66, h * .08)
      ..lineTo(w * .84, h * .25)
      ..lineTo(w * .50, h * .94)
      ..close();

    canvas.drawPath(
      silhouette,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFD8F3FF), Color(0xFFA2D2FF)],
        ).createShader(Offset.zero & size),
    );

    final facets = <Path>[
      Path()
        ..moveTo(w * .18, h * .25)
        ..lineTo(w * .36, h * .08)
        ..lineTo(w * .43, h * .25)
        ..lineTo(w * .50, h * .94)
        ..close(),
      Path()
        ..moveTo(w * .36, h * .08)
        ..lineTo(w * .66, h * .08)
        ..lineTo(w * .57, h * .25)
        ..lineTo(w * .43, h * .25)
        ..close(),
      Path()
        ..moveTo(w * .66, h * .08)
        ..lineTo(w * .84, h * .25)
        ..lineTo(w * .57, h * .25)
        ..close(),
      Path()
        ..moveTo(w * .43, h * .25)
        ..lineTo(w * .57, h * .25)
        ..lineTo(w * .50, h * .94)
        ..close(),
    ];

    final facetColors = [
      const Color(0xFFFFFFFF),
      const Color(0xFFD8F3FF),
      const Color(0xFFA2D2FF),
      const Color(0xFFEAF9FF),
    ];
    for (var i = 0; i < facets.length; i++) {
      canvas.drawPath(facets[i], Paint()..color = facetColors[i]);
    }

    canvas.drawPath(silhouette, outline);
    final innerLine = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: .9)
      ..strokeWidth = .45
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(w * .18, h * .25), Offset(w * .84, h * .25), innerLine);
    canvas.drawLine(Offset(w * .43, h * .25), Offset(w * .36, h * .08), innerLine);
    canvas.drawLine(Offset(w * .57, h * .25), Offset(w * .66, h * .08), innerLine);
    canvas.drawLine(Offset(w * .50, h * .94), Offset(w * .43, h * .25), innerLine);
    canvas.drawLine(Offset(w * .50, h * .94), Offset(w * .57, h * .25), innerLine);
  }

  @override
  bool shouldRepaint(covariant _MiniFacetedDiamondPainter oldDelegate) => false;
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
        ? [Colors.white.withValues(alpha: .08), Colors.white.withValues(alpha: .04)]
        : const [Color(0xFF1A1512), Color(0xFF1A1512)];

    final textColor = active ? const Color(0xFFFFD166) : Colors.white70;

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
                ? const Color(0xFFFFD166)
                : Colors.white.withValues(alpha: .22),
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
        ? const [Color(0xFF3A86FF), Color(0xFF8338EC)]
        : emojiColors;
        return Container(
      height: 18,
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
          const Icon(Icons.groups_rounded, size: 10, color: Colors.white),
          const SizedBox(width: 3),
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
    if (_contains(text, '🔥❤️👑⭐')) colors.addAll(warm);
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


/// Backwards-compatible name for existing profile integrations.
typedef StarMakerBadgeRow = StarMakerClassicBadgeRow;
