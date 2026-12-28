import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rustify_mobile/screens/detail_screen.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';

class SearchScreen extends StatefulWidget {
  final RustifyController controller;

  const SearchScreen({super.key, required this.controller});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _textController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _textController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      widget.controller.search(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final res = ctrl.searchResults;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _textController,
                onChanged: _onChanged,
                decoration: InputDecoration(
                  hintText: 'Search tracks, albums, artists...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ctrl.loadingSearch
                  ? const Center(child: CircularProgressIndicator())
                  : (ctrl.lastError != null && res == null)
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(ctrl.lastError!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: () => ctrl.search(_textController.text),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : res == null
                          ? const Center(child: Text('Search Spotify catalog via Rustify'))
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                              children: [
                                if (res.tracks.isEmpty &&
                                    res.albums.isEmpty &&
                                    res.playlists.isEmpty &&
                                    res.artists.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Center(child: Text('No results found')),
                                  ),
                            for (var i = 0; i < res.tracks.length; i++)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const CircleAvatar(child: Icon(Icons.music_note)),
                                title: Text(res.tracks[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text(res.tracks[i].artistNames, maxLines: 1, overflow: TextOverflow.ellipsis),
                                onTap: () => ctrl.playContext('spotify:search:${res.query}', 'Search', res.tracks, i),
                              ),
                            for (final card in [...res.playlists, ...res.albums, ...res.artists])
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const CircleAvatar(child: Icon(Icons.album)),
                                title: Text(card.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text('${card.kind} · ${card.subtitle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => DetailScreen(
                                      controller: ctrl,
                                      uri: card.uri,
                                      fallbackTitle: card.title,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
            ),
          ],
        );
      },
    );
  }
}
