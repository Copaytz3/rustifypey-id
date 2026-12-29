import 'package:flutter/material.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';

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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            Text('Settings', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(ctrl.username ?? 'Spotify Account'),
                subtitle: const Text('Private sandbox session'),
                trailing: TextButton(onPressed: ctrl.logout, child: const Text('Logout')),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final mode in RustifyThemeMode.values)
                          ChoiceChip(
                            label: Text(RustifyTheme.label(mode)),
                            selected: ctrl.themeMode == mode,
                            onSelected: (_) => ctrl.setThemeMode(mode),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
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
                          ChoiceChip(
                            label: Text(entry.value),
                            selected: ctrl.audioQuality == entry.key,
                            onSelected: (_) => ctrl.setAudioQuality(entry.key),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                title: const Text('Audio Cache'),
                subtitle: Text('$cacheMb MB used'),
                trailing: OutlinedButton(
                  onPressed: ctrl.clearAudioCache,
                  child: const Text('Clear Cache'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Card(
              child: ListTile(
                title: Text('RustifyPey.id'),
                subtitle: Text('Customized by RustifyPey.id · Based on Rustify (MIT License)'),
              ),
            ),
          ],
        );
      },
    );
  }
}
