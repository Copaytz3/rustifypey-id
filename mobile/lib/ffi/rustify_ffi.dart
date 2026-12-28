import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

abstract class RustifyBridge {
  Future<Map<String, dynamic>> init(String dataDir);
  Future<Map<String, dynamic>> startLogin();
  Future<Map<String, dynamic>> pollLogin(String deviceCode);
  Future<Map<String, dynamic>> logout();
  Future<Map<String, dynamic>> authStatus();
  Future<Map<String, dynamic>> command(Map<String, dynamic> payload);
  Map<String, dynamic> getPlayerState();
}

typedef _InitNative = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _InitDart = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _NoArgNative = Pointer<Utf8> Function();
typedef _NoArgDart = Pointer<Utf8> Function();
typedef _StrArgNative = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _StrArgDart = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _FreeNative = Void Function(Pointer<Utf8>);
typedef _FreeDart = void Function(Pointer<Utf8>);

class NativeRustifyBridge implements RustifyBridge {
  late final DynamicLibrary _lib;
  late final _InitDart _init;
  late final _NoArgDart _startLogin;
  late final _StrArgDart _pollLogin;
  late final _NoArgDart _logout;
  late final _NoArgDart _authStatus;
  late final _StrArgDart _command;
  late final _NoArgDart _getPlayerState;
  late final _FreeDart _freeString;

  NativeRustifyBridge() {
    _lib = _openLibrary();
    _init = _lib.lookupFunction<_InitNative, _InitDart>('rustify_init');
    _startLogin = _lib.lookupFunction<_NoArgNative, _NoArgDart>('rustify_start_login');
    _pollLogin = _lib.lookupFunction<_StrArgNative, _StrArgDart>('rustify_poll_login');
    _logout = _lib.lookupFunction<_NoArgNative, _NoArgDart>('rustify_logout');
    _authStatus = _lib.lookupFunction<_NoArgNative, _NoArgDart>('rustify_auth_status');
    _command = _lib.lookupFunction<_StrArgNative, _StrArgDart>('rustify_command');
    _getPlayerState =
        _lib.lookupFunction<_NoArgNative, _NoArgDart>('rustify_get_player_state');
    _freeString = _lib.lookupFunction<_FreeNative, _FreeDart>('rustify_free_string');
  }

  static DynamicLibrary _openLibrary() {
    if (Platform.isIOS || Platform.isMacOS) {
      return DynamicLibrary.process();
    }
    if (Platform.isAndroid || Platform.isLinux) {
      return DynamicLibrary.open('librustify_ffi.so');
    }
    if (Platform.isWindows) {
      return DynamicLibrary.open('rustify_ffi.dll');
    }
    throw UnsupportedError('Unsupported platform for rustify_ffi');
  }

  Map<String, dynamic> _takeJson(Pointer<Utf8> ptr) {
    if (ptr == nullptr) {
      return {'ok': false, 'error': 'rustify_ffi returned null'};
    }
    try {
      final raw = ptr.toDartString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return {'ok': false, 'error': 'unexpected JSON payload'};
    } finally {
      _freeString(ptr);
    }
  }

  Map<String, dynamic> _callWithString(_StrArgDart fn, String input) {
    final cStr = input.toNativeUtf8();
    try {
      return _takeJson(fn(cStr));
    } finally {
      malloc.free(cStr);
    }
  }

  @override
  Future<Map<String, dynamic>> init(String dataDir) async => _callWithString(_init, dataDir);

  @override
  Future<Map<String, dynamic>> startLogin() async => _takeJson(_startLogin());

  @override
  Future<Map<String, dynamic>> pollLogin(String deviceCode) async =>
      _callWithString(_pollLogin, jsonEncode({'device_code': deviceCode}));

  @override
  Future<Map<String, dynamic>> logout() async => _takeJson(_logout());

  @override
  Future<Map<String, dynamic>> authStatus() async => _takeJson(_authStatus());

  @override
  Future<Map<String, dynamic>> command(Map<String, dynamic> payload) async =>
      _callWithString(_command, jsonEncode(payload));

  @override
  Map<String, dynamic> getPlayerState() => _takeJson(_getPlayerState());
}

/// In-memory fake bridge for Flutter unit and widget tests.
class FakeRustifyBridge implements RustifyBridge {
  bool loggedIn;
  String? username;
  String? failNextCommand;
  Map<String, dynamic> playerStateData;
  List<Map<String, dynamic>> homeSections;
  List<Map<String, dynamic>> lyricsLines;
  int cacheBytes;

  FakeRustifyBridge({
    this.loggedIn = true,
    this.username = 'rustify_user',
    this.failNextCommand,
    this.cacheBytes = 12 * 1024 * 1024,
    List<Map<String, dynamic>>? homeSections,
    List<Map<String, dynamic>>? lyricsLines,
    Map<String, dynamic>? playerStateData,
  })  : homeSections = homeSections ??
            [
              {
                'title': 'Made for You',
                'subtitle': 'Daily picks',
                'uri': 'spotify:section:1',
                'cards': [
                  {
                    'uri': 'spotify:playlist:pl1',
                    'kind': 'playlist',
                    'title': 'Late Night Liquid',
                    'subtitle': 'Chill synth',
                    'artwork_url': null,
                    'round': false,
                  },
                ],
              },
            ],
        lyricsLines = lyricsLines ?? const [],
        playerStateData = playerStateData ??
            {
              'now_playing': null,
              'context_uri': '',
              'context_label': '',
              'playing': false,
              'paused': false,
              'audio_loading': false,
              'shuffle': false,
              'repeat': 'off',
              'position_ms': 0,
              'duration_ms': 0,
              'volume': 0.8,
              'error': null,
              'upcoming': [],
            };

  @override
  Future<Map<String, dynamic>> init(String dataDir) async => {
        'ok': true,
        'data': {'initialized': true, 'logged_in': loggedIn, 'username': username},
      };

  @override
  Future<Map<String, dynamic>> startLogin() async => {
        'ok': true,
        'data': {
          'device_code': 'dev-123',
          'user_code': 'RSTF-1234',
          'verification_uri': 'https://spotify.com/pair',
          'verification_uri_complete': 'https://spotify.com/pair?code=RSTF-1234',
          'expires_in': 600,
          'interval': 5,
        },
      };

  @override
  Future<Map<String, dynamic>> pollLogin(String deviceCode) async {
    loggedIn = true;
    username = 'rustify_user';
    return {
      'ok': true,
      'data': {'status': 'approved', 'logged_in': true, 'username': username},
    };
  }

  @override
  Future<Map<String, dynamic>> logout() async {
    loggedIn = false;
    username = null;
    return {
      'ok': true,
      'data': {'initialized': true, 'logged_in': false, 'username': null},
    };
  }

  @override
  Future<Map<String, dynamic>> authStatus() async => {
        'ok': true,
        'data': {'initialized': true, 'logged_in': loggedIn, 'username': username},
      };

  @override
  Future<Map<String, dynamic>> command(Map<String, dynamic> payload) async {
    if (failNextCommand != null) {
      final err = failNextCommand!;
      failNextCommand = null;
      return {'ok': false, 'error': err};
    }
    final cmd = payload['cmd'];
    switch (cmd) {
      case 'get_home':
        return {
          'ok': true,
          'data': {'greeting': 'Good evening', 'sections': homeSections},
        };
      case 'search':
        return {
          'ok': true,
          'data': {
            'query': payload['query'] ?? '',
            'tracks': [
              {
                'uri': 'spotify:track:1',
                'title': 'Midnight Echoes',
                'artist_names': 'Juno Vale',
                'duration_ms': 214000,
                'explicit': false,
                'playable': true,
              },
            ],
            'albums': [],
            'artists': [],
            'playlists': [],
          },
        };
      case 'get_library':
        return {
          'ok': true,
          'data': {
            'playlists': [
              {
                'uri': 'spotify:playlist:pl1',
                'title': 'Late Night Liquid',
                'subtitle': 'rustify_user',
                'artwork_url': null,
                'track_count': 12,
              },
            ],
            'albums': [],
            'artists': [],
          },
        };
      case 'get_liked_songs':
      case 'get_playlist':
        return {
          'ok': true,
          'data': {
            'uri': payload['uri'] ?? 'spotify:collection:tracks',
            'title': cmd == 'get_liked_songs' ? 'Liked Songs' : 'Late Night Liquid',
            'description': 'Playlist',
            'owner': 'rustify_user',
            'tracks': [
              {
                'uri': 'spotify:track:1',
                'title': 'Midnight Echoes',
                'artist_names': 'Juno Vale',
                'duration_ms': 214000,
                'explicit': false,
                'playable': true,
              },
            ],
          },
        };
      case 'get_lyrics':
        return {
          'ok': true,
          'data': {'synced': lyricsLines.isNotEmpty, 'lines': lyricsLines},
        };
      case 'play_context':
        final tracks = (payload['tracks'] as List?) ?? [];
        if (tracks.isNotEmpty) {
          playerStateData = {
            ...playerStateData,
            'now_playing': tracks.first,
            'playing': true,
            'paused': false,
            'duration_ms': (tracks.first as Map)['duration_ms'] ?? 200000,
          };
        }
        return {'ok': true, 'data': {'started': true}};
      case 'toggle_play_pause':
        final wasPlaying = (playerStateData['playing'] as bool?) ?? false;
        playerStateData = {
          ...playerStateData,
          'playing': !wasPlaying,
          'paused': wasPlaying,
        };
        return {'ok': true, 'data': {'ok': true}};
      case 'pause':
        playerStateData = {...playerStateData, 'playing': false, 'paused': true};
        return {'ok': true, 'data': {'paused': true}};
      case 'resume':
        playerStateData = {...playerStateData, 'playing': true, 'paused': false};
        return {'ok': true, 'data': {'paused': false}};
      case 'set_eq':
        return {'ok': true, 'data': {'enabled': payload['enabled'] == true}};
      case 'get_cache_stats':
        return {
          'ok': true,
          'data': {'bytes': cacheBytes, 'files': cacheBytes > 0 ? 4 : 0, 'max_bytes': 536870912},
        };
      case 'clear_audio_cache':
        cacheBytes = 0;
        return {'ok': true, 'data': {'cleared': true}};
      case 'set_audio_quality':
        return {'ok': true, 'data': {'quality': payload['quality'] ?? 'auto'}};
      default:
        return {'ok': true, 'data': {}};
    }
  }

  @override
  Map<String, dynamic> getPlayerState() => {'ok': true, 'data': playerStateData};
}
