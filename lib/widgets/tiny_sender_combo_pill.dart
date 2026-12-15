import 'package:flutter/material.dart';

class TinySenderComboPill extends StatelessWidget {
  const TinySenderComboPill({
    super.key, required this.sender, required this.receiver,
    required this.quantity, this.avatarUrl,
  });
  final String sender, receiver;
  final int quantity;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      height: 30,
      constraints: const BoxConstraints(maxWidth: 270),
      padding: const EdgeInsets.only(left: 3, right: 9),
      decoration: BoxDecoration(
        color: const Color(0xE91B1728),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x88FFD36B)),
        boxShadow: const [BoxShadow(color: Color(0x55300028), blurRadius: 10)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(
          radius: 11,
          backgroundColor: const Color(0xFF76513A),
          backgroundImage: avatarUrl != null && avatarUrl!.isNotEmpty ? NetworkImage(avatarUrl!) : null,
          child: avatarUrl == null || avatarUrl!.isEmpty
            ? Text(sender.isEmpty ? '?' : sender[0].toUpperCase(),
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900))
            : null,
        ),
        const SizedBox(width: 6),
        Flexible(child: Text('$sender sent to $receiver',
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))),
        if (quantity > 1) ...[
          const SizedBox(width: 5),
          Text('×$quantity', style: const TextStyle(color: Color(0xFFFFD36B), fontSize: 10, fontWeight: FontWeight.w900)),
        ],
      ]),
    ),
  );
}
