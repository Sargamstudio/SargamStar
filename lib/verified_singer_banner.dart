import 'package:flutter/material.dart';

class VerifiedSingerBanner extends StatelessWidget {
  const VerifiedSingerBanner({
    super.key,
    required this.isVerifiedSinger,
    this.label = 'Verified Singer',
    this.detail,
    this.onTap,
  });

  final bool isVerifiedSinger;
  final String label;
  final String? detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (!isVerifiedSinger) return const SizedBox.shrink();
    final suffix = detail?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Material(
        color: const Color(0xDFFF8B42),
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 14, height: 14,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Text('V', style: TextStyle(
                  color: Color(0xFFED8139), fontSize: 9, fontWeight: FontWeight.w900,
                )),
              ),
              const SizedBox(width: 5),
              Flexible(child: Text(
                suffix.isEmpty ? label : '$label  ·  $suffix',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 10,
                  fontWeight: FontWeight.w800),
              )),
            ]),
          ),
        ),
      ),
    );
  }
}
