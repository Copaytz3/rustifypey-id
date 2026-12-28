import 'package:flutter/material.dart';
import 'package:rustify_mobile/screens/detail_screen.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';

class LibraryScreen extends StatefulWidget {
  final RustifyController controller;

  const LibraryScreen({super.key, required this.controller});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.controller.libraryPlaylists.isEmpty && !widget.controller.loadingLibrary) {
      Future.microtask(() => widget.controller.loadLibrary());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        return RefreshIndicator(
          onRefresh: ctrl.loadLibrary,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
            children: [
              Text('Your Library', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    child: const Icon(Icons.favorite, color: Colors.black),
                  ),
                  title: const Text('Liked Songs'),
                  subtitle: const Text('Your saved Spotify tracks'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => DetailScreen(
                        controller: ctrl,
                        uri: 'spotify:collection:tracks',
                        fallbackTitle: 'Liked Songs',
                        likedSongs: true,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (ctrl.loadingLibrary && ctrl.libraryPlaylists.isEmpty)
                const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
              else if (ctrl.lastError != null && ctrl.libraryPlaylists.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(ctrl.lastError!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: ctrl.loadLibrary, child: const Text('Retry')),
                    ],
                  ),
                ),
              for (final pl in ctrl.libraryPlaylists)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(child: Icon(Icons.queue_music)),
                  title: Text((pl['title'] ?? 'Playlist').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${pl['track_count'] ?? 0} tracks · ${pl['subtitle'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => DetailScreen(
                        controller: ctrl,
                        uri: (pl['uri'] ?? '').toString(),
                        fallbackTitle: (pl['title'] ?? 'Playlist').toString(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
