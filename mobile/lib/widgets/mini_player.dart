import 'package:flutter/material.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';

class MiniPlayer extends StatelessWidget {
  final RustifyController controller;
  final VoidCallback onTap;

  const MiniPlayer({super.key, required this.controller, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final snap = controller.playerState;
        final track = snap.nowPlaying;
        if (track == null) return const SizedBox.shrink();

        final progress = snap.durationMs > 0
            ? (snap.positionMs / snap.durationMs).clamp(0.0, 1.0)
            : 0.0;

        return Material(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(16),
          elevation: 6,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: track.artworkUrl != null
                              ? Image.network(
                                  track.artworkUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(Icons.music_note),
                                )
                              : Container(
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
                                  child: const Icon(Icons.music_note),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(track.artistNames, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(snap.playing ? Icons.pause : Icons.play_arrow),
                        onPressed: controller.togglePlayPause,
                      ),
                    ],
                  ),
                ),
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                  child: LinearProgressIndicator(value: progress, minHeight: 2.5),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
