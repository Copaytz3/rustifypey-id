import 'package:flutter/material.dart';
import 'package:rustify_mobile/models/rustify_models.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';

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
    return Scaffold(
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
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(detail.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                              if (detail.subtitle.isNotEmpty)
                                Text(detail.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70)),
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
                    const SizedBox(height: 16),
                    for (var i = 0; i < detail.tracks.length; i++)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Text('${i + 1}', style: const TextStyle(color: Colors.white54)),
                        title: Text(detail.tracks[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(detail.tracks[i].artistNames, maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () => widget.controller.playContext(detail.uri, detail.title, detail.tracks, i),
                      ),
                  ],
                ),
    );
  }
}
