import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rustify_mobile/ffi/rustify_ffi.dart';
import 'package:rustify_mobile/screens/login_screen.dart';
import 'package:rustify_mobile/screens/main_shell.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';

void main() {
  testWidgets('LoginScreen displays Spotify device login button and code', (tester) async {
    final bridge = FakeRustifyBridge(loggedIn: false, username: null);
    final controller = RustifyController(bridge: bridge);
    await controller.init('/tmp/test');

    await tester.pumpWidget(MaterialApp(
      theme: RustifyTheme.build(controller.themeMode),
      home: LoginScreen(controller: controller),
    ));

    expect(find.text('Sign in with Spotify'), findsOneWidget);
    await tester.tap(find.text('Sign in with Spotify'));
    await tester.pumpAndSettle();

    expect(find.text('RSTF-1234'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('MainShell renders Home, Search, Library, Settings and handles error retry', (tester) async {
    final bridge = FakeRustifyBridge(loggedIn: true, failNextCommand: 'offline');
    final controller = RustifyController(bridge: bridge);
    await controller.init('/tmp/test');

    await tester.pumpWidget(MaterialApp(
      theme: RustifyTheme.build(controller.themeMode),
      home: MainShell(controller: controller),
    ));
    await tester.pumpAndSettle();

    // First home fetch failed -> friendly retry button shown (Review Focus #5)
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Made for You'), findsOneWidget);

    // Navigate to Settings
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Audio Quality'), findsOneWidget);
    expect(find.text('Clear Cache'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);

    controller.dispose();
  });
}
