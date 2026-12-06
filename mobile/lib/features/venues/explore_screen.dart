import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/states.dart';
import 'venue_card.dart';
import 'venues_repository.dart';

const _genres = [
  'techno',
  'house',
  'reggaeton',
  'pop',
  'electro',
  'latin',
  'hip-hop',
];

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onQuery(String q) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => ref.read(exploreFilterProvider.notifier).setQuery(q),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(exploreFilterProvider);
    final venues = ref.watch(exploreVenuesProvider);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text('Explore', style: t.headlineMedium)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NSpace.lg,
              0,
              NSpace.lg,
              NSpace.md,
            ),
            child: TextField(
              onChanged: _onQuery,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search clubs and bars',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: NSpace.lg),
              itemCount: _genres.length,
              separatorBuilder: (_, _) => const SizedBox(width: NSpace.sm),
              itemBuilder: (_, i) => FilterChip(
                label: Text(_genres[i]),
                selected: filter.genre == _genres[i],
                onSelected: (_) => ref
                    .read(exploreFilterProvider.notifier)
                    .toggleGenre(_genres[i]),
              ),
            ),
          ),
          const SizedBox(height: NSpace.md),
          Expanded(
            child: switch (venues) {
              AsyncData(:final value) when value.isEmpty => const EmptyState(
                icon: Icons.search_off,
                title: 'No venues found',
                message: 'Try another search or clear the genre filter.',
              ),
              AsyncData(:final value) => ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  NSpace.lg,
                  0,
                  NSpace.lg,
                  NSpace.xl,
                ),
                itemCount: value.length,
                separatorBuilder: (_, _) => const SizedBox(height: NSpace.md),
                itemBuilder: (_, i) => VenueCard(venue: value[i]),
              ),
              AsyncError(:final error) => ErrorState(
                error: error,
                onRetry: () => ref.invalidate(exploreVenuesProvider),
              ),
              _ => ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: NSpace.lg),
                itemCount: 6,
                separatorBuilder: (_, _) => const SizedBox(height: NSpace.md),
                itemBuilder: (_, _) =>
                    const SkeletonBox(height: 96, radius: NRadius.md),
              ),
            },
          ),
        ],
      ),
    );
  }
}
