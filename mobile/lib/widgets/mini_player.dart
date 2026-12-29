import 'package:flutter/material.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/widgets/glass_surface.dart';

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
        final accent = Theme.of(context).colorScheme.primary;

        return GestureDetector(
          onTap: onTap,
          child: GlassPanel(
            borderRadius: 20,
            opacity: 0.14,
            blur: 28,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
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
                                  color: accent.withValues(alpha: 0.25),
                                  child: const Icon(Icons.music_note),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              track.artistNames,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.68)),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          iconSize: 22,
                          color: const Color(0xFF12101A),
                          icon: Icon(snap.playing ? Icons.pause : Icons.play_arrow),
                          onPressed: controller.togglePlayPause,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 2.5,
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
              ],
            ),
          ),
        );
      },
    );
  }
}
