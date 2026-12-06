import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/location.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/states.dart';
import 'venue_card.dart';
import 'venues_map.dart';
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

  bool _locating = false;

  Future<void> _toggleNearMe() async {
    final ctrl = ref.read(exploreFilterProvider.notifier);
    if (ref.read(exploreFilterProvider).near != null) {
      ctrl.setNear(null);
      return;
    }
    setState(() => _locating = true);
    try {
      ctrl.setNear(await ref.read(locationServiceProvider).current());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(exploreFilterProvider);
    final venues = ref.watch(exploreVenuesProvider);
    final view = ref.watch(exploreViewProvider);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('Explore', style: t.headlineMedium),
        actions: [
          IconButton(
            tooltip: view == ExploreView.list ? 'Show map' : 'Show list',
            onPressed: () => ref.read(exploreViewProvider.notifier).toggle(),
            icon: Icon(
              view == ExploreView.list ? Icons.map_outlined : Icons.view_list,
            ),
          ),
          const SizedBox(width: NSpace.sm),
        ],
      ),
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
              itemCount: _genres.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: NSpace.sm),
              itemBuilder: (_, i) => i == 0
                  ? FilterChip(
                      avatar: _locating
                          ? const SizedBox.square(
                              dimension: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.near_me, size: 16),
                      label: const Text('Near me'),
                      selected: filter.near != null,
                      onSelected: _locating ? null : (_) => _toggleNearMe(),
                    )
                  : FilterChip(
                      label: Text(_genres[i - 1]),
                      selected: filter.genre == _genres[i - 1],
                      onSelected: (_) => ref
                          .read(exploreFilterProvider.notifier)
                          .toggleGenre(_genres[i - 1]),
                    ),
            ),
          ),
          const SizedBox(height: NSpace.md),
          Expanded(
            child: switch (venues) {
              AsyncData(:final value) when view == ExploreView.map => VenuesMap(
                venues: value,
                userLocation: filter.near,
              ),
              AsyncData(:final value) when value.isEmpty => const EmptyState(
                icon: Icons.search_off,
                title: 'No venues found',
                message: 'Try another search, or clear the filters.',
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
