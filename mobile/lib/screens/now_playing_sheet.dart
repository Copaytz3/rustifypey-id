import 'package:flutter/material.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';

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

        return Scaffold(
          appBar: AppBar(
            title: Text(snap.contextLabel.isEmpty ? 'Now Playing' : snap.contextLabel),
            centerTitle: true,
          ),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Player')),
                      ButtonSegment(value: 1, label: Text('Lyrics')),
                      ButtonSegment(value: 2, label: Text('EQ')),
                      ButtonSegment(value: 3, label: Text('Queue')),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => _selectTab(s.first),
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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              width: 240,
              height: 240,
              child: track.artworkUrl != null
                  ? Image.network(
                      track.artworkUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.album, size: 96),
                    )
                  : Container(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
                      child: const Icon(Icons.album, size: 96),
                    ),
            ),
          ),
          const SizedBox(height: 24),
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
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      track.artistNames,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  isLiked ? Icons.favorite : Icons.favorite_border,
                  color: isLiked ? Theme.of(context).colorScheme.primary : Colors.white70,
                ),
                onPressed: () => _toggleLike(track.uri),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Slider(
            value: curMs,
            max: maxMs,
            onChanged: (v) => ctrl.seek(v.round()),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(_fmtMs(snap.positionMs)), Text(_fmtMs(snap.durationMs))],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: Icon(Icons.shuffle, color: snap.shuffle ? Theme.of(context).colorScheme.primary : Colors.white54),
                onPressed: () => ctrl.setShuffle(!snap.shuffle),
              ),
              IconButton(icon: const Icon(Icons.skip_previous, size: 32), onPressed: ctrl.previous),
              FilledButton(
                style: FilledButton.styleFrom(shape: const CircleBorder(), padding: const EdgeInsets.all(18)),
                onPressed: ctrl.togglePlayPause,
                child: Icon(snap.playing ? Icons.pause : Icons.play_arrow, size: 32),
              ),
              IconButton(icon: const Icon(Icons.skip_next, size: 32), onPressed: ctrl.next),
              IconButton(
                icon: Icon(
                  snap.repeat == 'track' ? Icons.repeat_one : Icons.repeat,
                  color: snap.repeat != 'off' ? Theme.of(context).colorScheme.primary : Colors.white54,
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
      padding: const EdgeInsets.all(20),
      itemCount: lines.length,
      separatorBuilder: (context, index) => const SizedBox(height: 14),
      itemBuilder: (_, i) {
        final isActive = i == active;
        return InkWell(
          onTap: () => ctrl.seek(lines[i].startMs),
          child: Text(
            lines[i].text,
            style: TextStyle(
              fontSize: isActive ? 20 : 16,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              color: isActive ? Theme.of(context).colorScheme.primary : Colors.white54,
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
        SwitchListTile(
          title: const Text('6-Band Equalizer'),
          subtitle: const Text('Powered by rustify-audio DSP'),
          value: ctrl.eqEnabled,
          onChanged: (v) => ctrl.setEq(enabled: v, bandsDb: ctrl.eqBands),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in RustifyController.eqPresets.keys)
              ChoiceChip(
                label: Text(name),
                selected: ctrl.eqPreset == name,
                onSelected: (_) => ctrl.applyEqPreset(name),
              ),
          ],
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < _eqLabels.length; i++)
          Row(
            children: [
              SizedBox(width: 56, child: Text(_eqLabels[i])),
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
                width: 48,
                child: Text('${ctrl.eqBands[i] >= 0 ? '+' : ''}${ctrl.eqBands[i].toStringAsFixed(1)}'),
              ),
            ],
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
          leading: Text('${i + 1}'),
          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(t.artistNames, maxLines: 1, overflow: TextOverflow.ellipsis),
        );
      },
    );
  }
}
