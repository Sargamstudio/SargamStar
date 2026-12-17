import 'package:flutter/material.dart';

/// Classic StarMaker-style side combo banner shown above the room seats.
class GiftComboBanner extends StatelessWidget {
  const GiftComboBanner({
    super.key,
    required this.sender,
    required this.receiver,
    required this.giftIcon,
    required this.comboCount,
    this.senderAvatarUrl,
  });

  final String sender;
  final String receiver;
  final String giftIcon;
  final int comboCount;
  final String? senderAvatarUrl;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: .78, end: 1),
        duration: const Duration(milliseconds: 260),
        curve: Curves.elasticOut,
        builder: (context, scale, child) => Transform.scale(scale: scale, alignment: Alignment.centerLeft, child: child),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xEE51204D), Color(0xE91A1625), Color(0xDD9A4B19)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFFFD700), width: 1),
            boxShadow: const [BoxShadow(color: Color(0x775D174E), blurRadius: 12, spreadRadius: 1)],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 13,
              backgroundImage: senderAvatarUrl != null && senderAvatarUrl!.isNotEmpty
                  ? NetworkImage(senderAvatarUrl!) : null,
              child: senderAvatarUrl == null || senderAvatarUrl!.isEmpty
                  ? Text(sender.isEmpty ? '?' : sender.characters.first.toUpperCase(),
                      style: const TextStyle(fontSize: 10, color: Colors.white)) : null,
            ),
            const SizedBox(width: 6),
            Flexible(child: Text(sender, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.arrow_forward_rounded, size: 12, color: Color(0xFFFFD700))),
            Flexible(child: Text(receiver, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 10))),
            const SizedBox(width: 5),
            Text(giftIcon, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 4),
            Text('×$comboCount', style: const TextStyle(
                color: Color(0xFFFFD700), fontSize: 13, fontWeight: FontWeight.w900)),
          ]),
        ),
      ),
    );
  }
}
