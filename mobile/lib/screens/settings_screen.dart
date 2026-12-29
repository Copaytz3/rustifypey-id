import 'package:flutter/material.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';
import 'package:rustify_mobile/widgets/glass_surface.dart';

class SettingsScreen extends StatefulWidget {
  final RustifyController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _qualities = <String, String>{
    'auto': 'Auto',
    'low': 'Low (96k)',
    'normal': 'Normal (160k)',
    'high': 'High (256k)',
    'very_high': 'Very High (320k)',
    'lossless': 'Lossless FLAC',
  };

  @override
  void initState() {
    super.initState();
    Future.microtask(() => widget.controller.loadCacheStats());
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final cacheMb = (ctrl.cacheBytes / (1024 * 1024)).toStringAsFixed(1);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 175),
          children: [
            const Text(
              'Settings',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.3),
            ),
            const SizedBox(height: 16),
            GlassPanel(
              borderRadius: 18,
              opacity: 0.08,
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(ctrl.username ?? 'Spotify Account'),
                subtitle: Text('Private sandbox session', style: TextStyle(color: Colors.white.withValues(alpha: 0.65))),
                trailing: TextButton(onPressed: ctrl.logout, child: const Text('Logout')),
              ),
            ),
            const SizedBox(height: 12),
            GlassPanel(
              borderRadius: 18,
              opacity: 0.08,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final mode in RustifyThemeMode.values)
                        GlassPill(
                          label: RustifyTheme.label(mode),
                          selected: ctrl.themeMode == mode,
                          onTap: () => ctrl.setThemeMode(mode),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassPanel(
              borderRadius: 18,
              opacity: 0.08,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Audio Quality', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in _qualities.entries)
                        GlassPill(
                          label: entry.value,
                          selected: ctrl.audioQuality == entry.key,
                          onTap: () => ctrl.setAudioQuality(entry.key),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassPanel(
              borderRadius: 18,
              opacity: 0.08,
              child: ListTile(
                title: const Text('Audio Cache'),
                subtitle: Text('$cacheMb MB used', style: TextStyle(color: Colors.white.withValues(alpha: 0.65))),
                trailing: OutlinedButton(
                  onPressed: ctrl.clearAudioCache,
                  child: const Text('Clear Cache'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            GlassPanel(
              borderRadius: 18,
              opacity: 0.08,
              child: ListTile(
                title: const Text('RustifyPey.id', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  'Customized by RustifyPey.id · Based on Rustify (MIT License)',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
