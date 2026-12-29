import 'package:flutter/material.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/widgets/glass_surface.dart';

class NowPlayingSheet extends StatefulWidget {
  final RustifyController controller;

  const NowPlayingSheet({super.key, required this.controller});

  @override
  State<NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends State<NowPlayingSheet> {
  static const _eqLabels = ['60Hz', '230Hz', '910Hz', '3.6kHz', '7.5kHz', '14kHz'];
  int _tab = 0; // 0: Player, 1: Lyrics, 2: EQ, 3: Queue
  String? _loadedLyricsFor;
  final Set<String> _likedUris = {};

  void _ensureLyricsLoaded(String? uri) {
    if (_tab == 1 && uri != null && uri != _loadedLyricsFor) {
      _loadedLyricsFor = uri;
      Future.microtask(() => widget.controller.loadLyrics(uri));
    }
  }

  void _selectTab(int idx) {
    setState(() => _tab = idx);
    _ensureLyricsLoaded(widget.controller.playerState.nowPlaying?.uri);
  }

  Future<void> _toggleLike(String uri) async {
    final nextLiked = !_likedUris.contains(uri);
    setState(() {
      if (nextLiked) {
        _likedUris.add(uri);
      } else {
        _likedUris.remove(uri);
      }
    });
    await widget.controller.toggleLike(uri, nextLiked);
  }

  String _fmtMs(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 999999);
    final m = totalSec ~/ 60;
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final snap = ctrl.playerState;
        final track = snap.nowPlaying;
        _ensureLyricsLoaded(track?.uri);

        return RustifyBackdrop(
          mode: ctrl.themeMode,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text(
                snap.contextLabel.isEmpty ? 'Now Playing' : snap.contextLabel,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              centerTitle: true,
            ),
            body: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          GlassPill(label: 'Player', selected: _tab == 0, onTap: () => _selectTab(0)),
                          const SizedBox(width: 8),
                          GlassPill(label: 'Lyrics', selected: _tab == 1, onTap: () => _selectTab(1)),
                          const SizedBox(width: 8),
                          GlassPill(label: 'EQ', selected: _tab == 2, onTap: () => _selectTab(2)),
                          const SizedBox(width: 8),
                          GlassPill(label: 'Queue', selected: _tab == 3, onTap: () => _selectTab(3)),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: switch (_tab) {
                      0 => _buildPlayer(context, ctrl, track),
                      1 => _buildLyrics(context, ctrl),
                      2 => _buildEq(context, ctrl),
                      _ => _buildQueue(context, ctrl),
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlayer(BuildContext context, RustifyController ctrl, dynamic track) {
    final snap = ctrl.playerState;
    if (track == null) {
      return const Center(child: Text('Nothing playing yet'));
    }
    final maxMs = snap.durationMs > 0 ? snap.durationMs.toDouble() : 1.0;
    final curMs = snap.positionMs.toDouble().clamp(0.0, maxMs);
    final isLiked = _likedUris.contains(track.uri);
    final accent = Theme.of(context).colorScheme.primary;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 264,
            height: 264,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 32,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: track.artworkUrl != null
                ? Image.network(
                    track.artworkUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const Icon(Icons.album, size: 96),
                  )
                : Container(
                    color: accent.withValues(alpha: 0.2),
                    child: const Icon(Icons.album, size: 96),
                  ),
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      track.artistNames,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  isLiked ? Icons.favorite : Icons.favorite_border,
                  color: isLiked ? const Color(0xFFFF5C8A) : Colors.white70,
                ),
                onPressed: () => _toggleLike(track.uri),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Slider(
            value: curMs,
            max: maxMs,
            onChanged: (v) => ctrl.seek(v.round()),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_fmtMs(snap.positionMs), style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.65))),
              Text(_fmtMs(snap.durationMs), style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.65))),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: Icon(Icons.shuffle, color: snap.shuffle ? accent : Colors.white54),
                onPressed: () => ctrl.setShuffle(!snap.shuffle),
              ),
              IconButton(icon: const Icon(Icons.skip_previous, size: 34), onPressed: ctrl.previous),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: IconButton(
                  color: const Color(0xFF12101A),
                  icon: Icon(snap.playing ? Icons.pause : Icons.play_arrow, size: 34),
                  onPressed: ctrl.togglePlayPause,
                ),
              ),
              IconButton(icon: const Icon(Icons.skip_next, size: 34), onPressed: ctrl.next),
              IconButton(
                icon: Icon(
                  snap.repeat == 'track' ? Icons.repeat_one : Icons.repeat,
                  color: snap.repeat != 'off' ? accent : Colors.white54,
                ),
                onPressed: ctrl.cycleRepeat,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLyrics(BuildContext context, RustifyController ctrl) {
    if (ctrl.loadingLyrics) {
      return const Center(child: CircularProgressIndicator());
    }
    final lines = ctrl.lyrics?.lines ?? const [];
    if (lines.isEmpty) {
      return const Center(child: Text('No lyrics available for this track'));
    }
    final posMs = ctrl.playerState.positionMs;
    var active = 0;
    for (var i = 0; i < lines.length; i++) {
      if (posMs >= lines[i].startMs) active = i;
    }
    return ListView.separated(
      padding: const EdgeInsets.all(22),
      itemCount: lines.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (_, i) {
        final isActive = i == active;
        return InkWell(
          onTap: () => ctrl.seek(lines[i].startMs),
          child: Text(
            lines[i].text,
            style: TextStyle(
              fontSize: isActive ? 22 : 17,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.42),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEq(BuildContext context, RustifyController ctrl) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('6-Band Equalizer', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Powered by rustify-audio DSP'),
            value: ctrl.eqEnabled,
            onChanged: (v) => ctrl.setEq(enabled: v, bandsDb: ctrl.eqBands),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in RustifyController.eqPresets.keys)
              GlassPill(
                label: name,
                selected: ctrl.eqPreset == name,
                onTap: () => ctrl.applyEqPreset(name),
              ),
          ],
        ),
        const SizedBox(height: 16),
        GlassPanel(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              for (var i = 0; i < _eqLabels.length; i++)
                Row(
                  children: [
                    SizedBox(width: 54, child: Text(_eqLabels[i], style: const TextStyle(fontSize: 12))),
                    Expanded(
                      child: Slider(
                        min: -12,
                        max: 12,
                        divisions: 48,
                        value: ctrl.eqBands[i].clamp(-12, 12),
                        onChanged: (v) {
                          final next = List<double>.from(ctrl.eqBands);
                          next[i] = v;
                          ctrl.setEq(enabled: true, bandsDb: next, preset: 'Custom');
                        },
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${ctrl.eqBands[i] >= 0 ? '+' : ''}${ctrl.eqBands[i].toStringAsFixed(1)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQueue(BuildContext context, RustifyController ctrl) {
    final upcoming = ctrl.playerState.upcoming;
    if (upcoming.isEmpty) {
      return const Center(child: Text('Queue is empty'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: upcoming.length,
      itemBuilder: (_, i) {
        final t = upcoming[i];
        return ListTile(
          leading: Text('${i + 1}', style: TextStyle(color: Colors.white.withValues(alpha: 0.55))),
          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(t.artistNames, maxLines: 1, overflow: TextOverflow.ellipsis),
        );
      },
    );
  }
}
