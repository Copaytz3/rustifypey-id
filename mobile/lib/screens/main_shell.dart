import 'package:flutter/material.dart';
import 'package:rustify_mobile/screens/home_screen.dart';
import 'package:rustify_mobile/screens/library_screen.dart';
import 'package:rustify_mobile/screens/search_screen.dart';
import 'package:rustify_mobile/screens/settings_screen.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';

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

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            IndexedStack(index: _index, children: pages),
            if (widget.miniPlayer != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 8,
                child: widget.miniPlayer!,
              ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: 'Library'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
