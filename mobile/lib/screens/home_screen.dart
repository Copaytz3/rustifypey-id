import 'package:flutter/material.dart';
import 'package:rustify_mobile/models/rustify_models.dart';
import 'package:rustify_mobile/screens/detail_screen.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';

class HomeScreen extends StatefulWidget {
  final RustifyController controller;

  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ctrl.lastError ?? 'Could not load Home', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: ctrl.loadHome, child: const Text('Retry')),
                ],
              ),
            ),
          );
        }
        final home = ctrl.homeData!;
        return RefreshIndicator(
          onRefresh: ctrl.loadHome,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
            children: [
              Text(
                home.greeting.isEmpty ? 'Rustify' : home.greeting,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              for (final section in home.sections) ...[
                Text(
                  section.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 186,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: section.cards.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 12),
                    itemBuilder: (_, idx) {
                      final card = section.cards[idx];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _openCard(card),
                        child: SizedBox(
                          width: 136,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 130,
                                width: 136,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(card.round ? 68 : 14),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: card.artworkUrl != null
                                    ? Image.network(
                                        card.artworkUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) =>
                                            const Icon(Icons.music_note, size: 42),
                                      )
                                    : const Icon(Icons.music_note, size: 42),
                              ),
                              const SizedBox(height: 6),
                              Text(card.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(card.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white60)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ],
          ),
        );
      },
    );
  }
}
