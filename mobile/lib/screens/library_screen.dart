import 'package:flutter/material.dart';
import 'package:rustify_mobile/screens/detail_screen.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/widgets/glass_surface.dart';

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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 175),
            children: [
              const Text(
                'Library',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.3),
              ),
              const SizedBox(height: 14),
              GlassPanel(
                borderRadius: 16,
                opacity: 0.09,
                child: ListTile(
                  leading: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFC4B5FD), Color(0xFF7C3AED)],
                      ),
                    ),
                    child: const Icon(Icons.favorite_rounded, color: Colors.white),
                  ),
                  title: const Text('Liked Songs', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Saved tracks', style: TextStyle(color: Colors.white.withValues(alpha: 0.65))),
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
              const SizedBox(height: 14),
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
                  contentPadding: const EdgeInsets.symmetric(vertical: 2),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 46,
                      height: 46,
                      color: Colors.white.withValues(alpha: 0.1),
                      child: pl['artwork_url'] != null
                          ? Image.network(
                              pl['artwork_url'].toString(),
                              fit: BoxFit.cover,
                              errorBuilder: (c, e, s) => const Icon(Icons.queue_music),
                            )
                          : const Icon(Icons.queue_music),
                    ),
                  ),
                  title: Text(
                    (pl['title'] ?? 'Playlist').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Playlist · ${pl['track_count'] ?? 0} songs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.62)),
                  ),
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
