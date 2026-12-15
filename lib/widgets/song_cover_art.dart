import 'package:flutter/material.dart';
import '../services/song_catalog_service.dart';

/// Displays an uploaded song cover from Supabase Storage, with a safe fallback.
class SongCoverArt extends StatefulWidget {
  const SongCoverArt({
    super.key,
    required this.coverPath,
    this.size = 48,
    this.radius = 12,
    this.iconSize = 24,
    this.fallbackColor = const Color(0xFFFFE5EC),
    this.iconColor = const Color(0xFFFF557F),
  });

  final String? coverPath;
  final double size;
  final double radius;
  final double iconSize;
  final Color fallbackColor;
  final Color iconColor;

  @override
  State<SongCoverArt> createState() => _SongCoverArtState();
}

class _SongCoverArtState extends State<SongCoverArt> {
  late Future<String?> _coverUrl;

  @override
  void initState() {
    super.initState();
    _loadCover();
  }

  @override
  void didUpdateWidget(covariant SongCoverArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coverPath != widget.coverPath) _loadCover();
  }

  void _loadCover() {
    final path = widget.coverPath;
    _coverUrl = path == null || path.trim().isEmpty
        ? Future<String?>.value(null)
        : SongCatalogService().createCoverUrl(path);
  }

  Widget _fallback() => Container(
    width: widget.size,
    height: widget.size,
    color: widget.fallbackColor,
    alignment: Alignment.center,
    child: Icon(Icons.music_note_rounded,
      color: widget.iconColor, size: widget.iconSize),
  );

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: FutureBuilder<String?>(
          future: _coverUrl,
          builder: (context, snapshot) {
            final url = snapshot.data;
            if (snapshot.connectionState != ConnectionState.done ||
                url == null || url.isEmpty) {
              return _fallback();
            }
            return Image.network(
              url,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fallback(),
            );
          },
        ),
      ),
    );
  }
}
