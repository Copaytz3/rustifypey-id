import 'package:flutter/material.dart';
import 'package:rustify_mobile/models/rustify_models.dart';
import 'package:rustify_mobile/screens/detail_screen.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/widgets/glass_surface.dart';

class HomeScreen extends StatefulWidget {
  final RustifyController controller;

  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _facets = ['All', 'Music', 'Podcasts', 'Audiobooks'];
  String _selectedFacet = 'All';

  @override
  void initState() {
    super.initState();
    if (widget.controller.homeData == null && !widget.controller.loadingHome) {
      Future.microtask(() => widget.controller.loadHome());
    }
  }

  void _openCard(CardItem card) {
    if (card.track != null) {
      widget.controller.playContext(card.uri, card.title, [card.track!], 0);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailScreen(
          controller: widget.controller,
          uri: card.uri,
          fallbackTitle: card.title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        if (ctrl.loadingHome && ctrl.homeData == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (ctrl.homeData == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: GlassPanel(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(ctrl.lastError ?? 'Could not load Home', textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    FilledButton(onPressed: ctrl.loadHome, child: const Text('Retry')),
                  ],
                ),
              ),
            ),
          );
        }

        final home = ctrl.homeData!;
        final quickCards = home.sections.isNotEmpty
            ? home.sections.first.cards.take(5).toList()
            : const <CardItem>[];

        return RefreshIndicator(
          onRefresh: ctrl.loadHome,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 175),
            children: [
              // Desktop-style header row with logo + greeting
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/rustify_logo.png',
                      width: 30,
                      height: 30,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.music_note_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      home.greeting.isEmpty ? 'RustifyPey.id' : home.greeting,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Desktop-style filter pills (All / Music / Podcasts / Audiobooks)
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _facets.length,
                  separatorBuilder: (context, index) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final f = _facets[idx];
                    return GlassPill(
                      label: f,
                      selected: _selectedFacet == f,
                      onTap: () => setState(() => _selectedFacet = f),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Desktop-style compact frosted quick-access grid (Liked Songs + recent cards)
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 3.1,
                children: [
                  _QuickTile(
                    title: 'Liked Songs',
                    subtitle: 'Saved tracks',
                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFC4B5FD), Color(0xFF7C3AED)],
                        ),
                      ),
                      child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 22),
                    ),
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
                  for (final card in quickCards)
                    _QuickTile(
                      title: card.title,
                      subtitle: card.subtitle,
                      leading: SizedBox(
                        width: 48,
                        height: 48,
                        child: card.artworkUrl != null
                            ? Image.network(
                                card.artworkUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(Icons.music_note_rounded, size: 22),
                              )
                            : Container(
                                color: Colors.white.withValues(alpha: 0.1),
                                child: const Icon(Icons.music_note_rounded, size: 22),
                              ),
                      ),
                      onTap: () => _openCard(card),
                    ),
                ],
              ),
              const SizedBox(height: 22),

              // Horizontal carousels matching Desktop's "Made for you" / "Jump back in"
              for (final section in home.sections) ...[
                Text(
                  section.title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 204,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: section.cards.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 14),
                    itemBuilder: (_, idx) {
                      final card = section.cards[idx];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _openCard(card),
                        child: SizedBox(
                          width: 146,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 146,
                                width: 146,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(card.round ? 73 : 12),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    width: 0.8,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: card.artworkUrl != null
                                    ? Image.network(
                                        card.artworkUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) =>
                                            const Icon(Icons.music_note_rounded, size: 44),
                                      )
                                    : const Icon(Icons.music_note_rounded, size: 44),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                card.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                card.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.62)),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 22),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _QuickTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget leading;
  final VoidCallback onTap;

  const _QuickTile({
    required this.title,
    required this.subtitle,
    required this.leading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: GlassPanel(
        borderRadius: 12,
        opacity: 0.08,
        blur: 18,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(11)),
              child: leading,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.6)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
