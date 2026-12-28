import 'package:flutter_test/flutter_test.dart';
import 'package:rustify_mobile/ffi/rustify_ffi.dart';
import 'package:rustify_mobile/models/rustify_models.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';

void main() {
  test('PlayerStateSnapshot parses JSON track and playback flags', () {
    final snap = PlayerStateSnapshot.fromJson({
      'now_playing': {
        'uri': 'spotify:track:1',
        'title': 'Midnight Echoes',
        'artist_names': 'Juno Vale',
        'album_name': 'Velvet Horizon',
        'album_uri': 'spotify:album:1',
        'artwork_url': 'https://i.scdn.co/image/abc',
        'duration_ms': 214000,
        'explicit': false,
        'playable': true,
      },
      'context_uri': 'spotify:playlist:1',
      'context_label': 'Late Night',
      'playing': true,
      'paused': false,
      'audio_loading': false,
      'shuffle': true,
      'repeat': 'context',
      'position_ms': 42000,
      'duration_ms': 214000,
      'volume': 0.85,
      'error': null,
      'upcoming': [],
    });

    expect(snap.nowPlaying?.title, 'Midnight Echoes');
    expect(snap.playing, isTrue);
    expect(snap.shuffle, isTrue);
    expect(snap.repeat, 'context');
    expect(snap.positionMs, 42000);
  });

  test('RustifyController surfaces FFI errors without throwing and updates EQ/theme', () async {
    final bridge = FakeRustifyBridge(failNextCommand: 'network timeout');
    final controller = RustifyController(bridge: bridge);
    await controller.init('/tmp/rustify-test');

    await controller.loadHome();
    expect(controller.lastError, contains('network timeout'));

    await controller.setEq(enabled: true, bandsDb: [4, 2, 0, -1, 1, 3]);
    expect(controller.eqEnabled, isTrue);
    expect(controller.eqBands[0], 4.0);

    controller.setThemeMode(RustifyThemeMode.spotify);
    expect(controller.themeMode, RustifyThemeMode.spotify);
    controller.dispose();
  });
}
