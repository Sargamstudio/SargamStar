import 'package:flutter/material.dart';
import '../services/song_catalog_service.dart';

/// Reusable realtime list for Solo Songbook and Party Room song selection.
class UnifiedSongListWidget extends StatefulWidget {
  const UnifiedSongListWidget({
    super.key,
    required this.onSongSelected,
    this.dark = false,
    this.showSearch = true,
    this.queuedTitles = const <String>{},
  });
  final Future<void> Function(SongCatalogItem song) onSongSelected;
  final bool dark;
  final bool showSearch;
  final Set<String> queuedTitles;

  @override
  State<UnifiedSongListWidget> createState() => _UnifiedSongListWidgetState();
}

class _UnifiedSongListWidgetState extends State<UnifiedSongListWidget> {
  final _search = TextEditingController();
  late final Stream<List<SongCatalogItem>> _stream = SongCatalogService().watchSongs();

  @override
  void dispose() { _search.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final foreground = widget.dark ? Colors.white : const Color(0xFF25232B);
    return Column(children: [
      if (widget.showSearch)
        Padding(
          padding: const EdgeInsets.all(10),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: foreground),
            decoration: InputDecoration(
              hintText: 'Search song title or singer',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: widget.dark ? Colors.white10 : Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
        ),
      Expanded(child: StreamBuilder<List<SongCatalogItem>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('Song list error: ${snapshot.error}', style: TextStyle(color: foreground)));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final q = _search.text.trim().toLowerCase();
          final songs = snapshot.data!.where((s) =>
            q.isEmpty || s.title.toLowerCase().contains(q) || s.artistName.toLowerCase().contains(q)
          ).toList(growable: false);
          if (songs.isEmpty) return Center(child: Text('No songs found.', style: TextStyle(color: foreground)));
          return ListView.separated(
            itemCount: songs.length,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
            separatorBuilder: (_, __) => const SizedBox(height: 7),
            itemBuilder: (context, i) {
              final song = songs[i];
              final queued = widget.queuedTitles.contains(song.title.toLowerCase());
              return Material(
                color: widget.dark ? Colors.white10 : Colors.white,
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Color(0xFFFFE5EC), child: Icon(Icons.music_note, color: Color(0xFFFF557F))),
                  title: Text(song.title, style: TextStyle(color: foreground, fontWeight: FontWeight.w800)),
                  subtitle: Text(song.artistName, style: TextStyle(color: foreground.withOpacity(.65))),
                  trailing: Icon(queued ? Icons.check_circle : Icons.play_circle_fill, color: const Color(0xFFFF557F)),
                  onTap: () => widget.onSongSelected(song),
                ),
              );
            },
          );
        },
      )),
    ]);
  }
}
