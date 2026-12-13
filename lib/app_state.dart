import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reactive, app-wide profile and social state.
/// Cloud-backed authority must override this local cache after sign-in.
class SargamAppState extends ChangeNotifier {
  SargamAppState._();
  static final SargamAppState instance = SargamAppState._();

  static const _storageKey = 'sargam_star_app_state_v1';
  SharedPreferences? _preferences;
  bool _initialized = false;
  bool _saving = false;
  bool _storageUnavailable = false;

  String userName = 'Guest';
  String sid = '';
  int userLevel = 1;
  int userExp = 0;
  int userStars = 0;
  int goldCoins = 0;
  int silverCoins = 0;
  int diamonds = 0;
  int vipLevel = 0;
  Map<String, dynamic> familyData = <String, dynamic>{};
  Map<String, dynamic> myRoomData = <String, dynamic>{};
  List<Map<String, dynamic>> localDrafts = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> publishedCovers = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> notifications = <Map<String, dynamic>>[];
  String appLanguage = 'en';

  // Founder status is deliberately not restored from local storage. A trusted
  // backend must verify the account and set this value for the active session.
  bool isOfficialFounder = false;
  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      _preferences = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 4));
      final raw = _preferences?.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) _applyMap(decoded);
      }
    } catch (error, stackTrace) {
      _storageUnavailable = true;
      debugPrint('SargamAppState local restore unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
    if (sid.isEmpty) sid = _newSid();
    _initialized = true;
    notifyListeners();
    // Do not immediately retry a platform channel that failed during startup.
    if (!_storageUnavailable) await persist();
  }

  String _newSid() {
    final random = Random.secure();
    return List<String>.generate(16, (_) => random.nextInt(10).toString()).join();
  }

  void _applyMap(Map<String, dynamic> data) {
    userName = _string(data['userName'], userName);
    sid = _string(data['sid'], sid);
    userLevel = _int(data['userLevel'], userLevel);
    userExp = _int(data['userExp'], userExp);
    userStars = _int(data['userStars'], userStars);
    goldCoins = _int(data['goldCoins'], goldCoins);
    silverCoins = _int(data['silverCoins'], silverCoins);
    diamonds = _int(data['diamonds'], diamonds);
    vipLevel = _int(data['vipLevel'], vipLevel);
    familyData = _map(data['familyData']);
    myRoomData = _map(data['myRoomData']);
    localDrafts = _maps(data['localDrafts']);
    publishedCovers = _maps(data['publishedCovers']);
    notifications = _maps(data['notifications']);
    appLanguage = data['appLanguage'] == 'hi' ? 'hi' : 'en';
  }

  String _string(dynamic value, String fallback) =>
      value is String && value.isNotEmpty ? value : fallback;
  int _int(dynamic value, int fallback) => value is num ? value.toInt() : fallback;
  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
  List<Map<String, dynamic>> _maps(dynamic value) => value is List
      ? value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
      : <Map<String, dynamic>>[];

  Map<String, dynamic> _toMap() => <String, dynamic>{
        'userName': userName,
        'sid': sid,
        'userLevel': userLevel,
        'userExp': userExp,
        'userStars': userStars,
        'goldCoins': goldCoins,
        'silverCoins': silverCoins,
        'diamonds': diamonds,
        'vipLevel': vipLevel,
        'familyData': familyData,
        'myRoomData': myRoomData,
        'localDrafts': localDrafts,
        'publishedCovers': publishedCovers,
        'notifications': notifications,
        'appLanguage': appLanguage,
      };

  Future<void> persist() async {
    if (_saving || _storageUnavailable) return;
    _saving = true;
    try {
      _preferences ??= await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 4));
      await _preferences?.setString(_storageKey, jsonEncode(_toMap()));
    } catch (error, stackTrace) {
      _storageUnavailable = true;
      debugPrint('SargamAppState local save unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _saving = false;
    }
  }

  void _changed() {
    notifyListeners();
    persist();
  }

  void updateProfile({
    String? name,
    String? userSid,
    int? level,
    int? exp,
    int? stars,
    int? gold,
    int? silver,
    int? diamondCount,
    int? vip,
  }) {
    if (name != null) userName = name.trim().isEmpty ? userName : name.trim();
    if (userSid != null && RegExp(r'^\d{16}$').hasMatch(userSid)) sid = userSid;
    if (level != null) userLevel = max(1, level);
    if (exp != null) userExp = max(0, exp);
    if (stars != null) userStars = max(0, stars);
    if (gold != null) goldCoins = max(0, gold);
    if (silver != null) silverCoins = max(0, silver);
    if (diamondCount != null) diamonds = max(0, diamondCount);
    if (vip != null) vipLevel = max(0, vip);
    _changed();
  }

  void setLanguage(String language) {
    appLanguage = language == 'hi' ? 'hi' : 'en';
    _changed();
  }

  void setFamilyData(Map<String, dynamic> value) {
    familyData = Map<String, dynamic>.from(value);
    _changed();
  }

  void setRoomData(Map<String, dynamic> value) {
    myRoomData = Map<String, dynamic>.from(value);
    _changed();
  }

  void addDraft(Map<String, dynamic> draft) {
    localDrafts = [...localDrafts, Map<String, dynamic>.from(draft)];
    _changed();
  }

  void removeDraft(String id) {
    localDrafts = localDrafts.where((item) => item['id'] != id).toList();
    _changed();
  }

  void addPublishedCover(Map<String, dynamic> cover) {
    publishedCovers = [...publishedCovers, Map<String, dynamic>.from(cover)];
    _changed();
  }

  void addNotification(Map<String, dynamic> notification) {
    notifications = [Map<String, dynamic>.from(notification), ...notifications];
    _changed();
  }

  /// Call only after a trusted backend has verified founder ownership.
  void applyVerifiedFounderStatus(bool verified) {
    isOfficialFounder = verified;
    notifyListeners();
  }

  /// Founder gifts must be authorized and credited by the server. This method
  /// only calculates the client-side display cost; it cannot mint currency.
  int giftCoinCost(int listedCost) =>
      isOfficialFounder ? 0 : max(0, listedCost);
}
