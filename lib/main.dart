import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'onboarding_auth_screen.dart';
import 'recording_screen.dart';
import 'party_room_screen.dart';
import 'moment_screen.dart';
import 'message_screen.dart';
import 'profile_screen.dart';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Render Flutter immediately. Supabase initialization must not hold the
  // browser on the generated HTML loading screen indefinitely.
  runApp(const SargamStarBootstrap());
}

class SargamStarBootstrap extends StatefulWidget {
  const SargamStarBootstrap({super.key});

  @override
  State<SargamStarBootstrap> createState() => _SargamStarBootstrapState();
}

class _SargamStarBootstrapState extends State<SargamStarBootstrap> {
  late Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = _initializeBackend().timeout(
      const Duration(seconds: 30),
      onTimeout: () => throw StateError(
        'Supabase startup timed out after 15 seconds.',
      ),
    );
  }

  Future<void> _initializeBackend() async {
    await Supabase.initialize(
      url: sargamSupabaseUrl,
      publishableKey: sargamSupabasePublishableKey,
    );
  }

  void _retry() {
    setState(() {
      _initialization = _initializeBackend().timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw StateError(
          'Supabase startup timed out after 15 seconds.',
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          if (snapshot.hasError) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Scaffold(
                backgroundColor: const Color(0xFF171329),
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.graphic_eq_rounded,
                            color: Color(0xFFFF2E63), size: 72),
                        const SizedBox(height: 14),
                        const Text('SargamStar',
                            style: TextStyle(color: Colors.white, fontSize: 28,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 16),
                        const Text('SargamStar could not connect to its sign-in service. The exact error is:',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70)),
                        const SizedBox(height: 8),
                        SelectableText(
                          snapshot.error.toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFFFC6D5), fontSize: 12),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _retry,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          return const SargamStarApp();
        }
        return const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: Color(0xFF171329),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.graphic_eq_rounded,
                      color: Color(0xFFFF2E63), size: 72),
                  SizedBox(height: 14),
                  Text('SargamStar',
                      style: TextStyle(color: Colors.white, fontSize: 28,
                          fontWeight: FontWeight.w900)),
                  SizedBox(height: 18),
                  CircularProgressIndicator(color: Color(0xFFFF2E63)),
                ],
              ),
            ),
          ),
        );
      },
    );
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
class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 2;

  @override
  void initState() {
    super.initState();
    AppLanguage.language.addListener(_onLanguageChanged);
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppLanguage.language.removeListener(_onLanguageChanged);
    super.dispose();
  }

  // Build tabs only when first opened. This avoids initializing the
  // Moment feed, Party room, chat and Profile together at app startup.
  late final List<Widget?> _pages = List<Widget?>.filled(5, null)
    ..[2] = const SingHomeScreen();

  Widget _pageForIndex(int index) {
    switch (index) {
      case 0:
        return const MomentScreen();
      case 1:
        return const PartyScreen();
      case 2:
        return const SingHomeScreen();
      case 3:
        return const MessageScreen();
      case 4:
        return const ProfileScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  void _selectTab(int index) {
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
    return SafeArea(
      top: false,
      child: Container(
        height: 70,
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            _NavItem(
              icon: Icons.auto_awesome_outlined,
              activeIcon: Icons.auto_awesome,
              label: AppLanguage.text('Moment', 'मोमेंट'),
              selected: _selectedIndex == 0,
              onTap: () => _selectTab(0),
            ),
            _NavItem(
              icon: Icons.groups_outlined,
              activeIcon: Icons.groups,
              label: AppLanguage.text('Party', 'पार्टी'),
              selected: _selectedIndex == 1,
              onTap: () => _selectTab(1),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _selectTab(2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: AppColors.brandGradient,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.28),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.mic_rounded,
                        color: Colors.white,
                        size: 29,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppLanguage.text('Sing', 'गाएं'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _selectedIndex == 2
                            ? AppColors.primary
                            : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _NavItem(
              icon: Icons.chat_bubble_outline_rounded,
              activeIcon: Icons.chat_bubble_rounded,
              label: AppLanguage.text('Message', 'संदेश'),
              selected: _selectedIndex == 3,
              onTap: () => _selectTab(3),
            ),
            _NavItem(
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              label: AppLanguage.text('Me', 'मैं'),
              selected: _selectedIndex == 4,
              onTap: () => _selectTab(4),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.muted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, color: color, size: 23),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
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

  static const List<_Song> _songs = [
    _Song(
      title: 'Kesariya',
      artist: 'Arijit Singh',
      language: 'Hindi',
      duration: '4:28',
      tags: 'Romantic • Trending',
      color: Color(0xFFFFB36B),
      icon: Icons.favorite_rounded,
    ),
    _Song(
      title: 'Heeriye',
      artist: 'Jasleen Royal, Arijit Singh',
      language: 'Hindi',
      duration: '3:19',
      tags: 'Duet • Popular',
      color: Color(0xFFB7A2F7),
      icon: Icons.music_note_rounded,
    ),
    _Song(
      title: 'Apna Bana Le',
      artist: 'Arijit Singh',
      language: 'Hindi',
      duration: '4:21',
      tags: 'Love • Recommended',
      color: Color(0xFF79C9C1),
      icon: Icons.headphones_rounded,
    ),
    _Song(
      title: 'Channa Mereya',
      artist: 'Arijit Singh',
      language: 'Hindi',
      duration: '4:49',
      tags: 'Classic • Evergreen',
      color: Color(0xFFF28D9D),
      icon: Icons.star_rounded,
    ),
    _Song(
      title: 'Tum Hi Ho',
      artist: 'Arijit Singh',
      language: 'Hindi',
      duration: '4:22',
      tags: 'Romantic • All time hit',
      color: Color(0xFF79A9E8),
      icon: Icons.favorite_border_rounded,
    ),
  ];

  static const List<_Category> _categories = [
    _Category('Recommend', Icons.thumb_up_alt_rounded),
    _Category('Duet', Icons.people_alt_rounded),
    _Category('Daily Task', Icons.calendar_today_rounded),
    _Category('Hot Hits', Icons.local_fire_department_rounded),
    _Category('Artists', Icons.mic_external_on_rounded),
  ];

  @override
  void dispose() {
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
                  decoration: BoxDecoration(color: const Color(0xFFFFF4E5), borderRadius: BorderRadius.circular(10)),
                  child: const Text('Backing track is not loaded for this sample song. Recording currently captures your microphone only.', style: TextStyle(color: Color(0xFF8A5A13), fontSize: 11)),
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


  void _openRecording(BuildContext sheetContext, _Song song,
      {required String mode}) {
    Navigator.pop(sheetContext);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KaraokeRecordingScreen(
          songName: song.title,
          artistName: song.artist,
          mode: mode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final songs = _visibleSongs;
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildHeader()),
          SliverToBoxAdapter(child: _buildPromoBanner()),
          SliverToBoxAdapter(child: _buildCategories()),
          SliverToBoxAdapter(child: _buildSectionHeader()),
          if (songs.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'No songs found',
                  style: TextStyle(color: AppColors.muted),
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
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search songs, singers or artists',
                hintStyle:
                    const TextStyle(color: AppColors.muted, fontSize: 13),
                prefixIcon: const Icon(Icons.search_rounded,
                    color: AppColors.muted),
                suffixIcon: _searchController.text.isEmpty
                    ? const Icon(Icons.tune_rounded, color: AppColors.muted)
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ],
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
            onTap: () => setState(() => _selectedCategory = index),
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
            onPressed: () => _showSimpleMessage('All songs'),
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
    required this.language,
    required this.duration,
    required this.tags,
    required this.color,
    required this.icon,
  });

  final String title;
  final String artist;
  final String language;
  final String duration;
  final String tags;
  final Color color;
  final IconData icon;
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
