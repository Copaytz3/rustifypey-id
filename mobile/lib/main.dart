import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rustify_mobile/audio/rustify_audio_handler.dart';
import 'package:rustify_mobile/ffi/rustify_ffi.dart';
import 'package:rustify_mobile/screens/login_screen.dart';
import 'package:rustify_mobile/screens/main_shell.dart';
import 'package:rustify_mobile/screens/now_playing_sheet.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';
import 'package:rustify_mobile/widgets/mini_player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = RustifyController(bridge: NativeRustifyBridge());
  final dir = await getApplicationSupportDirectory();
  await controller.init(dir.path);

  await AudioService.init(
    builder: () => RustifyAudioHandler(controller),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'io.github.davidonchik.rustify.audio',
      androidNotificationChannelName: 'RustifyPey.id Playback',
      androidNotificationOngoing: true,
    ),
  );

  runApp(RustifyApp(controller: controller));
}

class RustifyApp extends StatelessWidget {
  final RustifyController controller;

  const RustifyApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'RustifyPey.id',
          debugShowCheckedModeBanner: false,
          theme: RustifyTheme.build(controller.themeMode),
          home: controller.loggedIn
              ? Builder(
                  builder: (ctx) => MainShell(
                    controller: controller,
                    miniPlayer: MiniPlayer(
                      controller: controller,
                      onTap: () => Navigator.of(ctx).push(
                        MaterialPageRoute(
                          fullscreenDialog: true,
                          builder: (_) => NowPlayingSheet(controller: controller),
                        ),
                      ),
                    ),
                  ),
                )
              : LoginScreen(controller: controller),
        );
      },
    );
  }
}
