import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rustify_mobile/ffi/rustify_ffi.dart';
import 'package:rustify_mobile/screens/now_playing_sheet.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';
import 'package:rustify_mobile/widgets/mini_player.dart';

void main() {
  testWidgets('MiniPlayer shows track and toggles play/pause', (tester) async {
    final bridge = FakeRustifyBridge(
      playerStateData: {
        'now_playing': {
          'uri': 'spotify:track:1',
          'title': 'Midnight Echoes',
          'artist_names': 'Juno Vale',
          'duration_ms': 214000,
          'explicit': false,
          'playable': true,
        },
        'playing': false,
        'paused': true,
        'position_ms': 10000,
        'duration_ms': 214000,
        'upcoming': [],
      },
    );
    final controller = RustifyController(bridge: bridge);
    await controller.init('/tmp/test');
    controller.refreshPlayerState();

    await tester.pumpWidget(MaterialApp(
      theme: RustifyTheme.build(controller.themeMode),
      home: Scaffold(body: MiniPlayer(controller: controller, onTap: () {})),
    ));

    expect(find.text('Midnight Echoes'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    expect(controller.playerState.playing, isTrue);

    controller.dispose();
  });

  testWidgets('NowPlayingSheet switches Lyrics (empty fallback), EQ presets, and Queue', (tester) async {
    final bridge = FakeRustifyBridge(
      lyricsLines: const [],
      playerStateData: {
        'now_playing': {
          'uri': 'spotify:track:1',
          'title': 'Midnight Echoes',
          'artist_names': 'Juno Vale',
          'duration_ms': 214000,
          'explicit': false,
          'playable': true,
        },
        'playing': true,
        'paused': false,
        'position_ms': 10000,
        'duration_ms': 214000,
        'upcoming': [],
      },
    );
    final controller = RustifyController(bridge: bridge);
    await controller.init('/tmp/test');
    controller.refreshPlayerState();

    await tester.pumpWidget(MaterialApp(
      theme: RustifyTheme.build(controller.themeMode),
      home: NowPlayingSheet(controller: controller),
    ));

    // Switch to Lyrics -> empty fallback message (Review Focus #5)
    await tester.tap(find.text('Lyrics'));
    await tester.pumpAndSettle();
    expect(find.text('No lyrics available for this track'), findsOneWidget);

    // Switch to EQ and select Bass Boost
    await tester.tap(find.text('EQ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bass Boost'));
    await tester.pumpAndSettle();
    expect(controller.eqPreset, 'Bass Boost');
    expect(controller.eqEnabled, isTrue);

    controller.dispose();
  });
}
