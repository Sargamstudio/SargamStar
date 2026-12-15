import 'package:flutter/material.dart';
import 'services/song_catalog_service.dart';
import 'widgets/song_cover_art.dart';

/// Live Party Room picker backed by the same Supabase catalog as Solo Studio.
class PartyRoomSongPicker extends StatefulWidget {
  const PartyRoomSongPicker({
    super.key,
    required this.queuedTitles,
    required this.onQueueSong,
    required this.onSingSong,
  });

  final Set<String> queuedTitles;
  final Future<void> Function(SongCatalogItem song) onQueueSong;
  final Future<void> Function(SongCatalogItem song) onSingSong;

  @override
  State<PartyRoomSongPicker> createState() => _PartyRoomSongPickerState();
}

class _PartyRoomSongPickerState extends State<PartyRoomSongPicker> {
  final TextEditingController _search = TextEditingController();
  String _category = 'All Indian';
  String _letter = '';
  bool _busy = false;
  late final Stream<List<SongCatalogItem>> _songsStream;
  static const _categories = <String>[
    'All Indian', 'Hindi', 'Punjabi', 'Regional', 'User Uploads',
  ];
  static const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  @override
  void initState() {
    super.initState();
    _songsStream = SongCatalogService().watchSongs();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesCategory(SongCatalogItem song) {
    switch (_category) {
      case 'Hindi':
        return song.language.toLowerCase() == 'hindi';
      case 'Punjabi':
        return song.language.toLowerCase() == 'punjabi';
      case 'Regional':
        return !{'hindi', 'punjabi', 'english'}.contains(song.language.toLowerCase());
      case 'User Uploads':
        return song.source == 'user_upload';
      default:
        return true;
    }
  }

  List<SongCatalogItem> _filter(List<SongCatalogItem> songs) {
    final query = _search.text.trim().toLowerCase();
    return songs.where((song) {
      final matchesText = query.isEmpty ||
          song.title.toLowerCase().contains(query) ||
          song.artistName.toLowerCase().contains(query);
      final matchesLetter = _letter.isEmpty ||
          song.title.trimLeft().toUpperCase().startsWith(_letter);
      return matchesText && matchesLetter && _matchesCategory(song);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .84,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 12, 14, MediaQuery.viewInsetsOf(context).bottom + 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 42, height: 4,
                decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(8)))),
              const SizedBox(height: 12),
              Row(children: [
                const Expanded(child: Text('Choose your karaoke song',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900))),
                IconButton(onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white70)),
              ]),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() => _letter = ''),
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search song title or singer',
                  hintStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                  prefixIcon: const Icon(Icons.search, color: Colors.white60),
                  filled: true, fillColor: Colors.white10,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: _categories.map((category) => Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: _category == category,
                    onSelected: (_) => setState(() { _category = category; _letter = ''; }),
                    selectedColor: const Color(0xFFFF557F),
                    backgroundColor: Colors.white10,
                    labelStyle: TextStyle(color: Colors.white, fontSize: 10,
                      fontWeight: _category == category ? FontWeight.w900 : FontWeight.w600),
                    side: BorderSide.none,
                  ),
                )).toList()),
              ),
              const SizedBox(height: 7),
              SizedBox(height: 27, child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _letterChip('All', ''),
                  ..._letters.split('').map((letter) => _letterChip(letter, letter)),
                ],
              )),
              const SizedBox(height: 8),
              Expanded(
                child: StreamBuilder<List<SongCatalogItem>>(
                  stream: _songsStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text('Songs could not load from the catalog. Please check the connection and try again.\\n\\nDetails: ${snapshot.error}',
                          textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                      ));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator(color: Color(0xFFFF557F)));
                    }
                    final songs = _filter(snapshot.data!);
                    if (songs.isEmpty) {
                      return const Center(child: Text('No matching karaoke tracks yet.',
                        style: TextStyle(color: Colors.white54)));
                    }
                    return ListView.separated(
                      itemCount: songs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 7),
                      itemBuilder: (context, index) {
                        final song = songs[index];
                        final queued = widget.queuedTitles.contains(song.title);
                        return Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(color: Colors.white.withOpacity(.055),
                            borderRadius: BorderRadius.circular(13)),
                          child: Row(children: [
                            SongCoverArt(
                              coverPath: song.coverPath,
                              size: 42,
                              radius: 10,
                              fallbackColor: const Color(0xFF583B76),
                              iconColor: Colors.white,
                            ),
                            const SizedBox(width: 9),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                              Text('${song.artistName} • ${song.language}',
                                maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white60, fontSize: 9)),
                              Text(song.lyricsLrc?.isNotEmpty == true ? 'LRC lyrics available' : 'Instrumental track',
                                style: const TextStyle(color: Color(0xFFFFC36B), fontSize: 9)),
                            ])),
                            const SizedBox(width: 5),
                            _action(queued ? 'Queued' : 'Queue', queued || _busy, () async {
                              await _run(() => widget.onQueueSong(song));
                            }, filled: false),
                            const SizedBox(width: 5),
                            _action('Sing', _busy, () async {
                              Navigator.pop(context);
                              await widget.onSingSong(song);
                            }, filled: true),
                          ]),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _letterChip(String label, String value) => GestureDetector(
    onTap: () => setState(() => _letter = value),
    child: Container(
      margin: const EdgeInsets.only(right: 5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _letter == value ? const Color(0xFFFF557F) : Colors.white10,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
    ),
  );

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Action failed: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _action(String label, bool disabled, VoidCallback onTap, {required bool filled}) =>
      Material(
        color: filled ? const Color(0xFFFF557F) : Colors.white12,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            child: Text(label, style: TextStyle(color: disabled ? Colors.white38 : Colors.white,
              fontSize: 9, fontWeight: FontWeight.w900)),
          ),
        ),
      );
}
