import 'package:flutter/material.dart';

const Map<String, String> nobleEffectLabels = {
  'celestial_dragon': 'DRAGON NOBLE',
  'cosmic_rocket': 'COSMIC NOBLE',
  'cyber_mecha': 'MECHA NOBLE',
  'cyber_phoenix': 'PHOENIX NOBLE',
};

const Map<String, IconData> nobleEffectIcons = {
  'celestial_dragon': Icons.whatshot_rounded,
  'cosmic_rocket': Icons.rocket_launch_rounded,
  'cyber_mecha': Icons.smart_toy_rounded,
  'cyber_phoenix': Icons.local_fire_department_rounded,
};

const Map<String, List<Color>> nobleEffectGradients = {
  'celestial_dragon': [Color(0xFFFFE08A), Color(0xFFFF8A32), Color(0xFFB91F35)],
  'cosmic_rocket': [Color(0xFF8CEBFF), Color(0xFF548BFF), Color(0xFF9A62FF)],
  'cyber_mecha': [Color(0xFF9BFFF1), Color(0xFF16C7D8), Color(0xFF2765C9)],
  'cyber_phoenix': [Color(0xFFFFA6F4), Color(0xFFB45BFF), Color(0xFFFFD36B)],
};

class NobleIdentityBadge extends StatelessWidget {
  const NobleIdentityBadge({super.key, required this.effectCode, this.compact = false});
  final String effectCode;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = nobleEffectGradients[effectCode];
    final label = nobleEffectLabels[effectCode];
    if (colors == null || label == null) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 8, vertical: compact ? 2 : 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(.82), width: .7),
        boxShadow: [BoxShadow(color: colors.first.withOpacity(.42), blurRadius: compact ? 7 : 12, spreadRadius: .3)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(nobleEffectIcons[effectCode] ?? Icons.workspace_premium_rounded,
          size: compact ? 9 : 12, color: Colors.white),
        SizedBox(width: compact ? 3 : 5),
        Text(compact ? 'NOBLE' : label,
          style: TextStyle(color: Colors.white, fontSize: compact ? 7 : 9,
            height: 1, letterSpacing: .45, fontWeight: FontWeight.w900,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 3)])),
      ]),
    );
  }
}

class NobleNameText extends StatelessWidget {
  const NobleNameText(this.name, {super.key, this.effectCode, this.style, this.maxLines = 1, this.textAlign});
  final String name;
  final String? effectCode;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final colors = nobleEffectGradients[effectCode];
    final base = style ?? const TextStyle(fontWeight: FontWeight.w900);
    final text = Text(name, maxLines: maxLines, overflow: TextOverflow.ellipsis,
      textAlign: textAlign, style: base.copyWith(color: colors == null ? base.color : Colors.white));
    if (colors == null) return text;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(colors: colors).createShader(bounds),
      child: text,
    );
  }
}
