import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'widgets/sargam_ad_banner.dart';
import 'app_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'onboarding_auth_screen.dart';
import 'recording_screen.dart';
import 'party_room_screen.dart';
import 'reels_screen.dart';
import 'message_screen.dart';
import 'profile_screen.dart';
import 'services/song_catalog_service.dart';
import 'indian_songbook_screen.dart';
import 'daily_task_screen.dart';
import 'sargam_social_messaging_addons.dart';

/// App-wide branding. Change these values to rebrand the application.
class AppColors {
  AppColors._();

  static const String appName = 'SargamStar';
  static const Color primary = Color(0xFFFF4D7D);
  static const Color secondary = Color(0xFFFF8A5B);
  static const Color background = Color(0xFFF7F7FB);
  static const Color surface = Colors.white;
  static const Color text = Color(0xFF242432);
  static const Color muted = Color(0xFF8B8B9A);
  static const Color border = Color(0xFFECECF2);
  static const Color dark = Color(0xFF171724);

  static const LinearGradient brandGradient = LinearGradient(
    colors: [primary, secondary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

const String sargamSupabaseUrl = 'https://grimmzdwfozmqnnehzqt.supabase.co';
const String sargamSupabasePublishableKey = 'sb_publishable_92XC9o4aIegYM0prpgI8Rw_5P5N6q4y';
bool sargamSupabaseReady = false;

Future<void> main() async {
  // Keep account authentication independent from optional voice/WebRTC startup.
  // LiveKit initializes WebRTC lazily on first Room use with default settings;
  // this avoids touching the JNI-backed voice stack while opening Signup/Login.
  WidgetsFlutterBinding.ensureInitialized();
  await SargamAppState.instance.initialize();

  // Supabase client initialization is also completed before the widget tree.
  // This is local SDK setup; network requests happen when auth methods run.
  sargamSupabaseReady = false;
  try {
    await Supabase.initialize(
      url: sargamSupabaseUrl,
      publishableKey: sargamSupabasePublishableKey,
    ).timeout(const Duration(seconds: 12));
    sargamSupabaseReady = true;
  } catch (error, stackTrace) {
    debugPrint('SargamStar Supabase initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
    sargamSupabaseReady = false;
  }

  runApp(const SargamStarApp());
  if (!kIsWeb) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(MobileAds.instance.initialize().then<void>((_) {}));
    });
  }
}

class SargamStarApp extends StatelessWidget {
  const SargamStarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppColors.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: AppColors.surface,
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.text,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const OnboardingFlowScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

// The navigation labels rebuild immediately when AppLanguage changes.
class _MainNavigationScreenState extends State<MainNavigationScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  Timer? _presenceTimer;
  bool _appForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppLanguage.language.addListener(_onLanguageChanged);
    unawaited(_touchOnlinePresence());
    _presenceTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_appForeground) unawaited(_touchOnlinePresence());
    });
  }

  Future<void> _touchOnlinePresence({bool online = true}) async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await client.from('profiles').update({
        'last_seen_at': online ? DateTime.now().toUtc().toIso8601String() : null,
      }).eq('id', uid);
    } catch (error) {
      debugPrint('Presence heartbeat failed: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appForeground = state == AppLifecycleState.resumed;
    if (_appForeground) {
      unawaited(_touchOnlinePresence());
    } else {
      unawaited(_touchOnlinePresence(online: false));
    }
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _presenceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_touchOnlinePresence(online: false));
    AppLanguage.language.removeListener(_onLanguageChanged);
    super.dispose();
  }

  // Build tabs only when first opened. This avoids initializing the
  // Moment feed, Party room, chat and Profile together at app startup.
  late final List<Widget?> _pages = List<Widget?>.filled(5, null)
    ..[0] = const SingHomeScreen();

  Widget _pageForIndex(int index) {
    switch (index) {
      case 0:
        return const SingHomeScreen();
      case 1:
        return const ReelsScreen();
      case 2:
        return const MessageScreen();
      case 3:
        return const _SargamSearchScreen();
      case 4:
        return const ProfileScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _pages[index] ??= _pageForIndex(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages
            .map((page) => page ?? const SizedBox.shrink())
            .toList(growable: false),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildBottomBar() {
    final user = Supabase.instance.client.auth.currentUser;
    final avatar = (user?.userMetadata?['avatar_url'] ?? '').toString();
    return SafeArea(
      top: false,
      child: Container(
        height: 66,
        decoration: const BoxDecoration(
          color: Colors.black,
          border: Border(top: BorderSide(color: Color(0xFF242424), width: .6)),
        ),
        child: Row(
          children: [
            _InstagramNavItem(icon: Icons.home_outlined, selected: _selectedIndex == 0, onTap: () => _selectTab(0)),
            _InstagramNavItem(icon: Icons.smart_display_outlined, selected: _selectedIndex == 1, onTap: () => _selectTab(1), reels: true),
            Expanded(child: InkWell(
              onTap: () => _selectTab(2),
              child: Stack(alignment: Alignment.center, children: [
                const Icon(Icons.send_outlined, color: Colors.white, size: 25),
                Positioned(right: 26, top: 17, child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle))),
              ]),
            )),
            _InstagramNavItem(icon: Icons.search, selected: _selectedIndex == 3, onTap: () => _selectTab(3)),
            Expanded(child: InkWell(
              onTap: () => _selectTab(4),
              child: Center(child: Stack(clipBehavior: Clip.none, children: [
                CircleAvatar(radius: 14, backgroundImage: avatar.isEmpty ? null : NetworkImage(avatar), child: avatar.isEmpty ? const Icon(Icons.person, color: Colors.white, size: 18) : null, backgroundColor: const Color(0xFF333333)),
                Positioned(right: -2, bottom: -1, child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle))),
              ])),
            )),
          ],
        ),
      ),
    );
  }

}

class _InstagramNavItem extends StatelessWidget {
  const _InstagramNavItem({required this.icon, required this.selected, required this.onTap, this.reels = false});
  final IconData icon;
  final bool selected;
  final bool reels;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Center(
        child: Container(
          width: reels ? 58 : 48,
          height: reels ? 42 : 48,
          decoration: BoxDecoration(
            color: reels && selected ? const Color(0xFF262626) : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Icon(icon, color: Colors.white, size: reels ? 27 : 26),
        ),
      ),
    ),
  );
}

class _SargamSearchScreen extends StatefulWidget {
  const _SargamSearchScreen();
  @override State<_SargamSearchScreen> createState() => _SargamSearchScreenState();
}
class _SargamSearchScreenState extends State<_SargamSearchScreen> {
  final controller = TextEditingController();
  List<Map<String,dynamic>> results = [];
  bool loading = false;
  Future<void> search(String value) async {
    final q = value.trim();
    if (q.length < 2) { setState(() => results=[]); return; }
    setState(() => loading=true);
    try {
      final rows = await Supabase.instance.client.from('profiles').select('id,username,display_name,avatar_url').or('username.ilike.%$q%,display_name.ilike.%$q%').limit(30);
      if (mounted) setState(() => results=(rows as List).map((e)=>Map<String,dynamic>.from(e)).toList());
    } catch (e) { debugPrint('Search failed: $e'); }
    finally { if (mounted) setState(()=>loading=false); }
  }
  @override void dispose(){controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black,foregroundColor: Colors.white,title: const Text('Search')),
    body: Column(children:[
      Padding(padding: const EdgeInsets.all(14),child:TextField(controller:controller,onChanged:search,style:const TextStyle(color:Colors.white),decoration:InputDecoration(hintText:'Search people',hintStyle:const TextStyle(color:Colors.white54),prefixIcon:const Icon(Icons.search,color:Colors.white70),filled:true,fillColor:const Color(0xFF202020),border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none)))),
      if(loading) const LinearProgressIndicator(),
      Expanded(child:ListView.builder(itemCount:results.length,itemBuilder:(context,i){
        final p=results[i];final avatar=(p['avatar_url']??'').toString();
        return ListTile(leading:CircleAvatar(backgroundImage:avatar.isEmpty?null:NetworkImage(avatar),child:avatar.isEmpty?const Icon(Icons.person):null),title:Text((p['display_name']??p['username']??'Singer').toString(),style:const TextStyle(color:Colors.white)),subtitle:Text('@${p['username']??''}',style:const TextStyle(color:Colors.white54)),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ReelCreatorProfileScreen(userId:p['id'].toString()))));
      })),
    ]),
  );
}


// -----------------------------------------------------------------------------
// SING HOME
// -----------------------------------------------------------------------------

class SingHomeScreen extends StatefulWidget {
  const SingHomeScreen({super.key});

  @override
  State<SingHomeScreen> createState() => _SingHomeScreenState();
}

class _SingHomeScreenState extends State<SingHomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedCategory = 0;

  List<_Song> _songs = [];
  StreamSubscription<List<SongCatalogItem>>? _catalogSubscription;
  bool _songsLoading = true;
  String? _songsError;

  static const List<_Category> _categories = [
    _Category('Recommend', Icons.thumb_up_alt_rounded),
    _Category('Duet', Icons.people_alt_rounded),
    _Category('Daily Task', Icons.calendar_today_rounded),
    _Category('Hot Hits', Icons.local_fire_department_rounded),
    _Category('Artists', Icons.mic_external_on_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs() async {
    await _catalogSubscription?.cancel();
    setState(() { _songsLoading = true; _songsError = null; });
    _catalogSubscription = SongCatalogService().watchSongs().listen((items) {
      const colors = [
        Color(0xFFFFB36B), Color(0xFFB7A2F7), Color(0xFF79C9C1),
        Color(0xFFF28D9D), Color(0xFF79A9E8),
      ];
      const icons = [
        Icons.favorite_rounded, Icons.music_note_rounded,
        Icons.headphones_rounded, Icons.star_rounded,
        Icons.favorite_border_rounded,
      ];
      final songs = items.asMap().entries.map((entry) {
        final item = entry.value;
        final minutes = (item.durationSeconds ~/ 60).toString();
        final seconds = (item.durationSeconds % 60).toString().padLeft(2, '0');
        return _Song(
          title: item.title, artist: item.artistName,
          duration: '$minutes:$seconds',
          tags: '${item.language} • Licensed',
          color: colors[entry.key % colors.length],
          icon: icons[entry.key % icons.length],
          audioPath: item.audioPath, lyricsLrc: item.lyricsLrc,
          licenseName: item.licenseName,
        );
      }).toList(growable: false);
      if (mounted) setState(() {
        _songs = songs; _songsLoading = false; _songsError = null;
      });
    }, onError: (Object error) {
      if (mounted) setState(() { _songsLoading = false; _songsError = error.toString(); });
    });
  }

  @override
  void dispose() {
    _catalogSubscription?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<_Song> get _visibleSongs {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _songs;
    return _songs
        .where((song) =>
            song.title.toLowerCase().contains(query) ||
            song.artist.toLowerCase().contains(query))
        .toList();
  }

  void _showSingOptions(_Song song) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  song.title,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(song.artist,
                    style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFFEAF7F0), borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    'Licensed backing track • ${song.licenseName}',
                    style: const TextStyle(color: Color(0xFF246B47), fontSize: 11),
                  ),
                ),
                const SizedBox(height: 12),
                _SingOptionTile(
                  icon: Icons.mic_rounded,
                  title: 'Solo',
                  subtitle: 'Sing this song by yourself',
                  onTap: () => _openRecording(sheetContext, song, mode: 'Solo'),
                ),
                _SingOptionTile(
                  icon: Icons.queue_music_rounded,
                  title: 'Start Duet',
                  subtitle: 'Record your part and invite others',
                  onTap: () => _openRecording(sheetContext, song, mode: 'Start Duet (Collab)'),
                ),
                _SingOptionTile(
                  icon: Icons.people_alt_rounded,
                  title: 'Join Duet',
                  subtitle: 'Find someone to sing with',
                  onTap: () => _openRecording(sheetContext, song, mode: 'Join Duet'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }


  Future<void> _openRecording(BuildContext sheetContext, _Song song,
      {required String mode}) async {
    Navigator.pop(sheetContext);
    try {
      final musicUrl = await SongCatalogService().createAudioUrl(song.audioPath);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => KaraokeRecordingScreen(
            songName: song.title,
            artistName: song.artist,
            mode: mode,
            musicUrl: musicUrl,
            lyricsLrc: song.lyricsLrc,
          ),
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load this licensed track: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final songs = _visibleSongs;
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildHeader()),
          SliverToBoxAdapter(child: _buildPromoBanner()),
          SliverToBoxAdapter(child: _buildHomeDailyCheckin()),
          const SliverToBoxAdapter(
            child: SargamAdBanner(adUnitId: 'ca-app-pub-9915425221287241/3157716492'),
          ),
          SliverToBoxAdapter(child: _buildCategories()),
          SliverToBoxAdapter(child: _buildSectionHeader()),
          if (_songsLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_songsError != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_rounded, color: AppColors.muted, size: 38),
                      const SizedBox(height: 10),
                      const Text('Song catalog could not load', style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(_songsError!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                      const SizedBox(height: 10),
                      TextButton.icon(onPressed: _loadSongs, icon: const Icon(Icons.refresh), label: const Text('Try again')),
                    ],
                  ),
                ),
              ),
            )
          else if (songs.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No licensed songs are available yet. Songs will appear here after an approved audio track and license are added to the catalog.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _SongTile(
                    song: songs[index],
                    onSing: () => _showSingOptions(songs[index]),
                  ),
                  childCount: songs.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  gradient: AppColors.brandGradient,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.graphic_eq_rounded,
                    color: Colors.white, size: 23),
              ),
              const SizedBox(width: 10),
              Text(
                AppColors.appName,
                style: const TextStyle(
                  fontSize: 21,
                  color: AppColors.text,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => _showSimpleMessage('Notifications'),
                icon: const Icon(Icons.notifications_none_rounded),
                color: AppColors.text,
              ),
              IconButton(
                onPressed: () => _showSimpleMessage('Recent activity'),
                icon: const Icon(Icons.history_rounded),
                color: AppColors.text,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SargamUserSearchBar(onSongQuery: (value) {
            _searchController.text = value;
            setState(() {});
          }),
        ],
      ),
    );
  }

  Widget _buildHomeDailyCheckin() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const DailyTaskScreen(),
            ),
          ),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFD77A), Color(0xFFFFAD45)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22C17A20),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF1CF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    color: Color(0xFF9B6416),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daily Check-in',
                        style: TextStyle(
                          color: Color(0xFF57380F),
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Claim your daily coins and rewards',
                        style: TextStyle(
                          color: Color(0xFF704B1B),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Color(0xFF704B1B),
                  size: 17,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPromoBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Container(
        height: 150,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: AppColors.brandGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.18),
              blurRadius: 16,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -28,
              child: Icon(
                Icons.mic_rounded,
                size: 160,
                color: Colors.white.withValues(alpha: 0.15),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'YOUR VOICE, YOUR STAGE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Let your voice shine!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Pick a song and start singing today.',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategories() {
    return SizedBox(
      height: 126,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 17),
        itemBuilder: (context, index) {
          final category = _categories[index];
          final selected = _selectedCategory == index;
          return GestureDetector(
            onTap: () {
              if (category.title == 'Daily Task') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DailyTaskScreen(),
                  ),
                );
                return;
              }
              setState(() => _selectedCategory = index);
            },
            child: SizedBox(
              width: 65,
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: selected ? AppColors.brandGradient : null,
                      color: selected ? null : AppColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.transparent : AppColors.border,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.2),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              )
                            ]
                          : [],
                    ),
                    child: Icon(
                      category.icon,
                      color: selected ? Colors.white : AppColors.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    category.title,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.15,
                      color: selected ? AppColors.primary : AppColors.text,
                      fontWeight:
                          selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      child: Row(
        children: [
          const Text(
            'Songs for you',
            style: TextStyle(
              fontSize: 18,
              color: AppColors.text,
              fontWeight: FontWeight.w900,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const IndianSongbookScreen()),
          ),
            child: const Text(
              'See all',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSimpleMessage(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label will be available in a later part.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _Song {
  const _Song({
    required this.title,
    required this.artist,
    required this.duration,
    required this.tags,
    required this.color,
    required this.icon,
    required this.audioPath,
    required this.licenseName,
    this.lyricsLrc,
  });

  final String title;
  final String artist;
  final String duration;
  final String tags;
  final Color color;
  final IconData icon;
  final String audioPath;
  final String licenseName;
  final String? lyricsLrc;
}

class _Category {
  const _Category(this.title, this.icon);

  final String title;
  final IconData icon;
}

class _SongTile extends StatelessWidget {
  const _SongTile({required this.song, required this.onSing});

  final _Song song;
  final VoidCallback onSing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: song.color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(song.icon, color: song.color, size: 29),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
                const SizedBox(height: 5),
                Text(
                  '${song.tags}  •  ${song.duration}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 34,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.all(Radius.circular(18)),
              ),
              child: ElevatedButton.icon(
                onPressed: onSing,
                icon: const Icon(Icons.mic_rounded, size: 14),
                label: const Text('Sing'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shadowColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  textStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SingOptionTile extends StatelessWidget {
  const _SingOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 3),
      leading: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.10),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: AppColors.primary),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: AppColors.muted, fontSize: 11),
      ),
      trailing: const Icon(Icons.chevron_right_rounded,
          color: AppColors.muted),
      onTap: onTap,
    );
  }
}

// -----------------------------------------------------------------------------
// PLACEHOLDER TABS - detailed screens will be developed in later parts.
// -----------------------------------------------------------------------------

// MomentScreen is implemented in moment_screen.dart.

class PartyScreen extends StatelessWidget {
  const PartyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PartyDiscoveryScreen();
  }
}

// MessageScreen is implemented in message_screen.dart.

// ProfileScreen is implemented in profile_screen.dart.
