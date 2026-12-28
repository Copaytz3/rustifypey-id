import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:rustify_mobile/ffi/rustify_ffi.dart';
import 'package:rustify_mobile/models/rustify_models.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';

class RustifyController extends ChangeNotifier {
  final RustifyBridge bridge;

  bool initialized = false;
  bool loggedIn = false;
  String? username;
  String? lastError;

  RustifyThemeMode themeMode = RustifyThemeMode.liquidGlass;
  String audioQuality = 'auto';
  int cacheBytes = 0;

  HomeData? homeData;
  bool loadingHome = false;

  SearchResults? searchResults;
  bool loadingSearch = false;

  List<Map<String, dynamic>> libraryPlaylists = const [];
  bool loadingLibrary = false;

  LyricsData? lyrics;
  bool loadingLyrics = false;

  bool eqEnabled = false;
  String eqPreset = 'Flat';
  List<double> eqBands = [0, 0, 0, 0, 0, 0];

  PlayerStateSnapshot playerState = const PlayerStateSnapshot();
  String? _lastPlayerStateJson;
  Timer? _pollTimer;

  static const Map<String, List<double>> eqPresets = {
    'Flat': [0, 0, 0, 0, 0, 0],
    'Bass Boost': [6, 4.5, 1.5, 0, 0.5, 1],
    'Vocal': [-1.5, -0.5, 2.5, 4.5, 3, 1],
    'Underwater': [4, 2, -2, -6, -9, -11],
    'Lo-Fi': [-3, 1.5, 3, 1, -4, -7],
  };

  RustifyController({required this.bridge});

  Future<void> init(String dataDir) async {
    final res = await bridge.init(dataDir);
    if (res['ok'] == true && res['data'] is Map<String, dynamic>) {
      final data = res['data'] as Map<String, dynamic>;
      initialized = true;
      loggedIn = (data['logged_in'] as bool?) ?? false;
      username = data['username'] as String?;
      lastError = null;
      _startPolling();
    } else {
      lastError = (res['error'] ?? 'Failed to initialize Rustify').toString();
    }
    notifyListeners();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (loggedIn) {
        refreshPlayerState();
      }
    });
  }

  void refreshPlayerState() {
    final res = bridge.getPlayerState();
    if (res['ok'] == true && res['data'] is Map<String, dynamic>) {
      final encoded = jsonEncode(res['data']);
      if (encoded == _lastPlayerStateJson) return;
      _lastPlayerStateJson = encoded;
      playerState = PlayerStateSnapshot.fromJson(res['data'] as Map<String, dynamic>);
      notifyListeners();
    }
  }

  Future<DeviceLoginInfo?> startDeviceLogin() async {
    final res = await bridge.startLogin();
    if (res['ok'] == true && res['data'] is Map<String, dynamic>) {
      lastError = null;
      notifyListeners();
      return DeviceLoginInfo.fromJson(res['data'] as Map<String, dynamic>);
    }
    lastError = (res['error'] ?? 'Could not start login').toString();
    notifyListeners();
    return null;
  }

  Future<String> pollDeviceLogin(String deviceCode) async {
    final res = await bridge.pollLogin(deviceCode);
    if (res['ok'] == true && res['data'] is Map<String, dynamic>) {
      final data = res['data'] as Map<String, dynamic>;
      final status = (data['status'] ?? 'pending').toString();
      if (data['logged_in'] == true) {
        loggedIn = true;
        username = data['username'] as String?;
        lastError = null;
        notifyListeners();
      }
      return status;
    }
    lastError = (res['error'] ?? 'Login poll failed').toString();
    notifyListeners();
    return 'error';
  }

  Future<void> logout() async {
    await bridge.logout();
    loggedIn = false;
    username = null;
    homeData = null;
    libraryPlaylists = const [];
    playerState = const PlayerStateSnapshot();
    notifyListeners();
  }

  Future<Map<String, dynamic>?> _runCmd(Map<String, dynamic> payload) async {
    final res = await bridge.command(payload);
    if (res['ok'] == true) {
      lastError = null;
      return res['data'] is Map<String, dynamic> ? res['data'] as Map<String, dynamic> : {};
    }
    lastError = (res['error'] ?? 'Command failed').toString();
    notifyListeners();
    return null;
  }

  Future<void> loadHome() async {
    loadingHome = true;
    notifyListeners();
    final data = await _runCmd({'cmd': 'get_home'});
    if (data != null) {
      homeData = HomeData.fromJson(data);
    }
    loadingHome = false;
    notifyListeners();
  }

  Future<void> search(String query) async {
    if (query.trim().isEmpty) {
      searchResults = null;
      notifyListeners();
      return;
    }
    loadingSearch = true;
    notifyListeners();
    final data = await _runCmd({'cmd': 'search', 'query': query});
    if (data != null) {
      searchResults = SearchResults.fromJson(data);
    }
    loadingSearch = false;
    notifyListeners();
  }

  Future<void> loadLibrary() async {
    loadingLibrary = true;
    notifyListeners();
    final data = await _runCmd({'cmd': 'get_library'});
    if (data != null) {
      libraryPlaylists = ((data['playlists'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
    }
    loadingLibrary = false;
    notifyListeners();
  }

  Future<DetailCollection?> loadDetail(String uri, {bool likedSongs = false}) async {
    if (likedSongs) {
      final data = await _runCmd({'cmd': 'get_liked_songs'});
      if (data == null) return null;
      return DetailCollection(
        uri: (data['uri'] ?? 'spotify:collection:tracks') as String,
        title: (data['title'] ?? 'Liked Songs') as String,
        subtitle: 'Your saved tracks',
        tracks: ((data['tracks'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(TrackItem.fromJson)
            .toList(),
      );
    }
    if (uri.startsWith('spotify:album:')) {
      final data = await _runCmd({'cmd': 'get_album', 'uri': uri});
      if (data == null) return null;
      return DetailCollection(
        uri: uri,
        title: (data['title'] ?? 'Album') as String,
        subtitle: (data['artist_names'] ?? '') as String,
        artworkUrl: data['artwork_url'] as String?,
        tracks: ((data['tracks'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(TrackItem.fromJson)
            .toList(),
      );
    }
    if (uri.startsWith('spotify:artist:')) {
      final data = await _runCmd({'cmd': 'get_artist', 'uri': uri});
      if (data == null) return null;
      return DetailCollection(
        uri: uri,
        title: (data['name'] ?? 'Artist') as String,
        subtitle: (data['bio'] ?? 'Top Tracks') as String,
        artworkUrl: data['artwork_url'] as String?,
        tracks: ((data['top_tracks'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(TrackItem.fromJson)
            .toList(),
      );
    }
    final data = await _runCmd({'cmd': 'get_playlist', 'uri': uri});
    if (data == null) return null;
    return DetailCollection(
      uri: uri,
      title: (data['title'] ?? 'Playlist') as String,
      subtitle: (data['owner'] ?? '') as String,
      artworkUrl: data['artwork_url'] as String?,
      tracks: ((data['tracks'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(TrackItem.fromJson)
          .toList(),
    );
  }

  Future<void> playContext(
    String contextUri,
    String contextLabel,
    List<TrackItem> tracks,
    int startIndex,
  ) async {
    await _runCmd({
      'cmd': 'play_context',
      'context_uri': contextUri,
      'context_label': contextLabel,
      'tracks': tracks.map((t) => t.toJson()).toList(),
      'start_index': startIndex,
    });
    refreshPlayerState();
  }

  Future<void> togglePlayPause() async {
    await _runCmd({'cmd': 'toggle_play_pause'});
    refreshPlayerState();
  }

  Future<void> pause() async {
    await _runCmd({'cmd': 'pause'});
    refreshPlayerState();
  }

  Future<void> resume() async {
    await _runCmd({'cmd': 'resume'});
    refreshPlayerState();
  }

  Future<void> next() async {
    await _runCmd({'cmd': 'next'});
    refreshPlayerState();
  }

  Future<void> previous() async {
    await _runCmd({'cmd': 'previous'});
    refreshPlayerState();
  }

  Future<void> seek(int positionMs) async {
    await _runCmd({'cmd': 'seek', 'position_ms': positionMs});
    refreshPlayerState();
  }

  Future<void> setShuffle(bool enabled) async {
    await _runCmd({'cmd': 'set_shuffle', 'enabled': enabled});
    refreshPlayerState();
  }

  Future<void> cycleRepeat() async {
    final nextMode = switch (playerState.repeat) {
      'off' => 'context',
      'context' => 'track',
      _ => 'off',
    };
    await _runCmd({'cmd': 'set_repeat', 'mode': nextMode});
    refreshPlayerState();
  }

  Future<void> toggleLike(String uri, bool liked) async {
    await _runCmd({'cmd': 'toggle_like', 'uri': uri, 'liked': liked});
  }

  Future<void> loadLyrics(String trackUri) async {
    loadingLyrics = true;
    notifyListeners();
    final data = await _runCmd({'cmd': 'get_lyrics', 'track_uri': trackUri});
    lyrics = data != null ? LyricsData.fromJson(data) : const LyricsData(synced: false, lines: []);
    loadingLyrics = false;
    notifyListeners();
  }

  Future<void> setEq({required bool enabled, required List<double> bandsDb, String? preset}) async {
    eqEnabled = enabled;
    eqBands = List<double>.from(bandsDb);
    if (preset != null) eqPreset = preset;
    await _runCmd({'cmd': 'set_eq', 'enabled': enabled, 'bands_db': eqBands});
    notifyListeners();
  }

  Future<void> applyEqPreset(String name) async {
    final preset = eqPresets[name];
    if (preset == null) return;
    await setEq(enabled: true, bandsDb: preset, preset: name);
  }

  Future<void> loadCacheStats() async {
    final data = await _runCmd({'cmd': 'get_cache_stats'});
    if (data != null) {
      cacheBytes = (data['bytes'] as num?)?.toInt() ?? 0;
      notifyListeners();
    }
  }

  Future<void> clearAudioCache() async {
    await _runCmd({'cmd': 'clear_audio_cache'});
    await loadCacheStats();
  }

  Future<void> setAudioQuality(String quality) async {
    final data = await _runCmd({'cmd': 'set_audio_quality', 'quality': quality});
    if (data != null) {
      audioQuality = (data['quality'] ?? quality).toString();
      notifyListeners();
    }
  }

  void setThemeMode(RustifyThemeMode mode) {
    themeMode = mode;
    notifyListeners();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}
