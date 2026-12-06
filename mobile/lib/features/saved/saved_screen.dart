import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/storage/saved_store.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/states.dart';
import '../events/event_card.dart';
import '../events/events_repository.dart';
import '../venues/venue_card.dart';
import '../venues/venues_repository.dart';

class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedProvider).value ?? const SavedItems();
    final t = Theme.of(context).textTheme;
    final empty = saved.venues.isEmpty && saved.events.isEmpty;

    return Scaffold(
      appBar: AppBar(title: Text('Saved', style: t.headlineMedium)),
      body: empty
          ? EmptyState(
              icon: Icons.favorite_border,
              title: 'Nothing saved yet',
              message: 'Tap the heart on a venue or event to keep it here.',
              action: OutlinedButton(
                onPressed: () => context.go('/explore'),
                child: const Text('Explore venues'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(NSpace.lg),
              children: [
                if (saved.events.isNotEmpty) ...[
                  Text('Events', style: t.titleLarge),
                  const SizedBox(height: NSpace.md),
                  for (final id in saved.events)
                    Padding(
                      padding: const EdgeInsets.only(bottom: NSpace.lg),
                      child: ref
                          .watch(eventProvider(id))
                          .when(
                            data: (e) => EventCard(event: e),
                            loading: () => const EventCardSkeleton(),
                            error: (_, _) => const SizedBox.shrink(),
                          ),
                    ),
                ],
                if (saved.venues.isNotEmpty) ...[
                  Text('Venues', style: t.titleLarge),
                  const SizedBox(height: NSpace.md),
                  for (final id in saved.venues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: NSpace.md),
                      child: ref
                          .watch(venueProvider(id))
                          .when(
                            data: (v) => VenueCard(venue: v),
                            loading: () => const SkeletonBox(
                              height: 96,
                              radius: NRadius.md,
                            ),
                            error: (_, _) => const SizedBox.shrink(),
                          ),
                    ),
                ],
              ],
            ),
    );
  }
}
