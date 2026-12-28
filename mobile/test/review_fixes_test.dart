import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rustify_mobile/ffi/rustify_ffi.dart';
import 'package:rustify_mobile/screens/library_screen.dart';
import 'package:rustify_mobile/screens/search_screen.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';

class _ArtistOnlySearchBridge extends FakeRustifyBridge {
  @override
  Future<Map<String, dynamic>> command(Map<String, dynamic> payload) async {
    if (payload['cmd'] == 'search') {
      return {
        'ok': true,
        'data': {
          'query': payload['query'] ?? '',
          'tracks': [],
          'albums': [],
          'playlists': [],
          'artists': [
            {
              'uri': 'spotify:artist:1',
              'kind': 'artist',
              'title': 'Juno Vale',
              'subtitle': 'Artist',
              'artwork_url': null,
              'round': true,
            },
          ],
        },
      };
    }
    return super.command(payload);
  }
}

void main() {
  test('RustifyController does not spam notifyListeners when playerState is unchanged', () async {
    final bridge = FakeRustifyBridge(loggedIn: true);
    final controller = RustifyController(bridge: bridge);
    await controller.init('/tmp/test');

    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.refreshPlayerState();
    controller.refreshPlayerState();
    controller.refreshPlayerState();

    // At most 1 notification for the first snapshot, not 3 identical rebuilds.
    expect(notifications, lessThanOrEqualTo(1));
    controller.dispose();
  });

  testWidgets('SearchScreen does not show No results found for artist-only results', (tester) async {
    final controller = RustifyController(bridge: _ArtistOnlySearchBridge());
    await controller.init('/tmp/test');
    await controller.search('juno');

    await tester.pumpWidget(MaterialApp(
      theme: RustifyTheme.build(controller.themeMode),
      home: Scaffold(body: SearchScreen(controller: controller)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Juno Vale'), findsOneWidget);
    expect(find.text('No results found'), findsNothing);
    controller.dispose();
  });

  testWidgets('LibraryScreen shows Retry button when loadLibrary fails', (tester) async {
    final bridge = FakeRustifyBridge(loggedIn: true, failNextCommand: 'server down');
    final controller = RustifyController(bridge: bridge);
    await controller.init('/tmp/test');

    await tester.pumpWidget(MaterialApp(
      theme: RustifyTheme.build(controller.themeMode),
      home: Scaffold(body: LibraryScreen(controller: controller)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    controller.dispose();
  });
}
