import 'package:flutter/material.dart';

class CongratsRewardDialog {
  static Future<void> show(
    BuildContext context, {
    required int silverCoins,
    required int goldCoins,
    String? subtitle,
  }) async {
    final rewardText = [
      if (silverCoins > 0) '+$silverCoins Silver Coins',
      if (goldCoins > 0) '+$goldCoins Gold Coins',
    ].join('  •  ');
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 30),
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFCF6),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFFFFD77A), width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0x44000000), blurRadius: 24, offset: Offset(0, 12)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFFFFE7A3), Color(0xFFFFB84D)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(Icons.card_giftcard_rounded,
                    color: Color(0xFF9B5B00), size: 54),
              ),
              const SizedBox(height: 18),
              const Text('Congrats!',
                  style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900,
                      color: Color(0xFF5B3A16))),
              const SizedBox(height: 9),
              Text(rewardText.isEmpty ? 'Reward received!' : rewardText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800,
                      color: Color(0xFFB87813))),
              if (subtitle != null) ...[
                const SizedBox(height: 7),
                Text(subtitle, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF8A7A68))),
              ],
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFF4F91),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('GOT IT',
                      style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
