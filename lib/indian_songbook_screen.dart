import 'package:flutter/material.dart';
import 'services/auto_lyrics_sync_service.dart';
import 'services/lrc_parser.dart';
import 'services/song_catalog_service.dart';
import 'recording_screen.dart';
import 'widgets/song_cover_art.dart';

class IndianSongbookScreen extends StatefulWidget {
  const IndianSongbookScreen({super.key});

  @override
  State<IndianSongbookScreen> createState() => _IndianSongbookScreenState();
}

class _IndianSongbookScreenState extends State<IndianSongbookScreen> {
  final TextEditingController _search = TextEditingController();
  String _category = 'All Indian';
  String _letter = '';
  bool _opening = false;

  static const _filters = ['All Indian', 'Hindi', 'Punjabi', 'Regional', 'User Uploads'];
  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<SongCatalogItem> _visible(List<SongCatalogItem> source) {
    final query = _search.text.trim().toLowerCase();
    final songs = source.where((song) {
      final language = song.language.toLowerCase();
      final categoryMatch = switch (_category) {
        'Hindi' => language == 'hindi',
        'Punjabi' => language == 'punjabi',
        'Regional' => !{'hindi', 'punjabi', 'english'}.contains(language),
        'User Uploads' => song.source == 'user_upload',
        _ => true,
      };
      final textMatch = query.isEmpty || song.title.toLowerCase().contains(query) ||
          song.artistName.toLowerCase().contains(query);
      final letterMatch = _letter.isEmpty || song.title.trimLeft().toUpperCase().startsWith(_letter);
      return categoryMatch && textMatch && letterMatch;
    }).toList();
    songs.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return songs;
  }

  Future<void> _startFreeStyle() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const KaraokeRecordingScreen(
          songTitle: 'Free Style',
          artistName: 'SARGAM STAR',
          mode: 'Free Style',
          lyricsLrc: '[00:00.00]SARGAM STAR',
          freeStyle: true,
        ),
      ));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _sing(SongCatalogItem song) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final catalog = SongCatalogService();
      final url = await catalog.createAudioUrl(song.audioPath);
      final rawLyrics = (song.lyrics ?? song.lyricsLrc ?? '').trim();
      var lrc = (song.autoSyncedLrc ?? song.lyricsLrc ?? '').trim();
      if (lrc.isEmpty || LrcParser.parse(lrc).isEmpty) {
        lrc = AutoLyricsSyncService().generateLrc(rawLyrics, Duration(seconds: song.durationSeconds));
        if (lrc.isNotEmpty) {
          try {
            await AutoLyricsSyncService().syncAndSave(
              songId: song.id,
              rawLyrics: rawLyrics,
              trackDuration: Duration(seconds: song.durationSeconds),
            );
          } catch (_) {
            // The generated lyrics still play even if the cache write is denied.
          }
        }
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => KaraokeRecordingScreen(
          songTitle: song.title,
          artistName: song.artistName,
          mode: 'Solo',
          musicUrl: url,
          lyricsLrc: lrc,
        ),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open song: $error')));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(title: const Text('Indian Karaoke Songbook',
        style: TextStyle(fontWeight: FontWeight.w900))),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() => _letter = ''),
              decoration: InputDecoration(
                hintText: 'Search song title or singer',
                prefixIcon: const Icon(Icons.search),
                filled: true, fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              ),
            ),
          ),
          SizedBox(height: 43, child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            children: _filters.map((filter) => Padding(
              padding: const EdgeInsets.only(right: 7),
              child: ChoiceChip(
                label: Text(filter),
                selected: _category == filter,
                onSelected: (_) => setState(() { _category = filter; _letter = ''; }),
                selectedColor: const Color(0xFFFFDCE6),
                labelStyle: TextStyle(color: _category == filter ? const Color(0xFFB52B55) : const Color(0xFF494653),
                  fontSize: 11, fontWeight: FontWeight.w800),
                side: BorderSide.none,
              ),
            )).toList(),
          )),
          SizedBox(height: 35, child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            children: [
              _letterChip('All', ''),
              ..._alphabet.split('').map((letter) => _letterChip(letter, letter)),
            ],
          )),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Material(
              color: const Color(0xFF241D32),
              borderRadius: BorderRadius.circular(15),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFE0EA),
                  child: Icon(Icons.mic_rounded, color: Color(0xFFFF557F)),
                ),
                title: const Text('Free Style', style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
                subtitle: const Text('09:00 • No music • Sing or play your own instrument',
                  style: TextStyle(color: Color(0xFFC8B9D3), fontSize: 10)),
                trailing: const Icon(Icons.arrow_forward_ios_rounded,
                  color: Color(0xFFFF82B0), size: 17),
                onTap: _opening ? null : _startFreeStyle,
              ),
            ),
          ),
          Expanded(child: StreamBuilder<List<SongCatalogItem>>(
            stream: SongCatalogService().watchSongs(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return Center(child: Text('Songbook error: ${snapshot.error}'));
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final songs = _visible(snapshot.data!);
              if (songs.isEmpty) return const Center(child: Text('No songs match this filter yet.'));
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                itemCount: songs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final song = songs[index];
                  return ListTile(
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    leading: SongCoverArt(
                      coverPath: song.coverPath,
                      size: 48,
                      radius: 12,
                    ),
                    title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                    subtitle: Text('${song.artistName} • ${song.language}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: _opening ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFFF557F), size: 28),
                    onTap: _opening ? null : () => _sing(song),
                  );
                },
              );
            },
          )),
        ]),
      ),
    );
  }

  Widget _letterChip(String label, String value) => GestureDetector(
    onTap: () => setState(() => _letter = value),
    child: Container(
      margin: const EdgeInsets.only(right: 5, bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: _letter == value ? const Color(0xFFFF557F) : Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900,
        color: _letter == value ? Colors.white : const Color(0xFF4D4A58))),
    ),
  );
}
