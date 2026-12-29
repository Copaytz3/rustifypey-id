import 'package:flutter/material.dart';
import 'package:rustify_mobile/models/rustify_models.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/widgets/glass_surface.dart';

class DetailScreen extends StatefulWidget {
  final RustifyController controller;
  final String uri;
  final String fallbackTitle;
  final bool likedSongs;

  const DetailScreen({
    super.key,
    required this.controller,
    required this.uri,
    required this.fallbackTitle,
    this.likedSongs = false,
  });

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  DetailCollection? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await widget.controller.loadDetail(widget.uri, likedSongs: widget.likedSongs);
    if (!mounted) return;
    setState(() {
      _detail = res;
      _loading = false;
      if (res == null) _error = widget.controller.lastError ?? 'Failed to load items';
    });
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return RustifyBackdrop(
      mode: widget.controller.themeMode,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(detail?.title ?? widget.fallbackTitle)),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : detail == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? 'Failed to load'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Retry')),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
                    children: [
                      GlassPanel(
                        borderRadius: 20,
                        opacity: 0.09,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: SizedBox(
                                width: 72,
                                height: 72,
                                child: detail.artworkUrl != null
                                    ? Image.network(
                                        detail.artworkUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (c, e, s) => const Icon(Icons.album, size: 36),
                                      )
                                    : Container(
                                        color: Colors.white.withValues(alpha: 0.1),
                                        child: Icon(widget.likedSongs ? Icons.favorite_rounded : Icons.album, size: 34),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(detail.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                                  if (detail.subtitle.isNotEmpty)
                                    Text(
                                      detail.subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.68)),
                                    ),
                                ],
                              ),
                            ),
                            if (detail.tracks.isNotEmpty)
                              FilledButton.icon(
                                onPressed: () => widget.controller.playContext(detail.uri, detail.title, detail.tracks, 0),
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('Play'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (var i = 0; i < detail.tracks.length; i++)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Text('${i + 1}', style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
                          title: Text(detail.tracks[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            detail.tracks[i].artistNames,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.62)),
                          ),
                          onTap: () => widget.controller.playContext(detail.uri, detail.title, detail.tracks, i),
                        ),
                    ],
                  ),
      ),
    );
  }
}
