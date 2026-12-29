import 'package:flutter/material.dart';
import 'package:rustify_mobile/screens/home_screen.dart';
import 'package:rustify_mobile/screens/library_screen.dart';
import 'package:rustify_mobile/screens/search_screen.dart';
import 'package:rustify_mobile/screens/settings_screen.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/widgets/glass_surface.dart';

class MainShell extends StatefulWidget {
  final RustifyController controller;
  final Widget? miniPlayer;

  const MainShell({super.key, required this.controller, this.miniPlayer});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(controller: widget.controller),
      SearchScreen(controller: widget.controller),
      LibraryScreen(controller: widget.controller),
      SettingsScreen(controller: widget.controller),
    ];

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final accent = Theme.of(context).colorScheme.primary;
        return RustifyBackdrop(
          mode: widget.controller.themeMode,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  IndexedStack(index: _index, children: pages),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.miniPlayer != null) ...[
                            widget.miniPlayer!,
                            const SizedBox(height: 8),
                          ],
                          GlassPanel(
                            borderRadius: 26,
                            opacity: 0.11,
                            blur: 28,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _NavItem(
                                  icon: _index == 0 ? Icons.home_rounded : Icons.home_outlined,
                                  label: 'Home',
                                  selected: _index == 0,
                                  accent: accent,
                                  onTap: () => setState(() => _index = 0),
                                ),
                                _NavItem(
                                  icon: Icons.search_rounded,
                                  label: 'Search',
                                  selected: _index == 1,
                                  accent: accent,
                                  onTap: () => setState(() => _index = 1),
                                ),
                                _NavItem(
                                  icon: _index == 2 ? Icons.library_music_rounded : Icons.library_music_outlined,
                                  label: 'Library',
                                  selected: _index == 2,
                                  accent: accent,
                                  onTap: () => setState(() => _index = 2),
                                ),
                                _NavItem(
                                  icon: _index == 3 ? Icons.settings_rounded : Icons.settings_outlined,
                                  label: 'Settings',
                                  selected: _index == 3,
                                  accent: accent,
                                  onTap: () => setState(() => _index = 3),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? accent : Colors.white.withValues(alpha: 0.65);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
