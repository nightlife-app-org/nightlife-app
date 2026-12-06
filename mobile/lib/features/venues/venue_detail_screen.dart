import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/cover_image.dart';
import '../../core/widgets/save_button.dart';
import '../../core/widgets/states.dart';
import '../events/event_card.dart';
import '../events/events_repository.dart';
import 'venue.dart';
import 'venues_repository.dart';

class VenueDetailScreen extends ConsumerWidget {
  const VenueDetailScreen({super.key, required this.idOrSlug});
  final String idOrSlug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venue = ref.watch(venueProvider(idOrSlug));
    return switch (venue) {
      AsyncData(:final value) => _VenueView(venue: value),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(),
        body: ErrorState(
          error: error,
          onRetry: () => ref.invalidate(venueProvider(idOrSlug)),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _VenueView extends ConsumerWidget {
  const _VenueView({required this.venue});
  final Venue venue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final events = ref.watch(venueEventsProvider(venue.id));
    final open = venue.isOpenNow;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 280,
            actions: [
              SaveButton.venue(venue.id),
              const SizedBox(width: NSpace.sm),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: CoverImage(url: venue.coverImageUrl),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(NSpace.lg),
            sliver: SliverList.list(
              children: [
                Text(venue.name, style: t.headlineMedium),
                const SizedBox(height: NSpace.xs),
                Text(
                  '${venue.address}, ${venue.city}',
                  style: t.bodyMedium?.copyWith(color: NColors.textSecondary),
                ),
                const SizedBox(height: NSpace.md),
                Wrap(
                  spacing: NSpace.sm,
                  runSpacing: NSpace.sm,
                  children: [
                    if (open != null) TagChip(open ? 'Open now' : 'Closed now'),
                    TagChip('${venue.minAge}+'),
                    if (venue.dressCode != null) TagChip(venue.dressCode!),
                    for (final g in venue.genres) TagChip(g),
                  ],
                ),
                if (venue.description.isNotEmpty) ...[
                  const SizedBox(height: NSpace.lg),
                  Text(
                    venue.description,
                    style: t.bodyLarge?.copyWith(color: NColors.textSecondary),
                  ),
                ],
                if (venue.openingHours.isNotEmpty) ...[
                  const SizedBox(height: NSpace.xl),
                  Text('Opening hours', style: t.titleLarge),
                  const SizedBox(height: NSpace.sm),
                  for (final h in venue.openingHours)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            child: Text(
                              Fmt.weekdays[h.dayOfWeek],
                              style: t.bodyLarge,
                            ),
                          ),
                          Text(
                            '${h.opensAt} – ${h.closesAt}',
                            style: t.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: NSpace.xl),
                Text('Upcoming events', style: t.titleLarge),
                const SizedBox(height: NSpace.md),
                ...switch (events) {
                  AsyncData(:final value) when value.isEmpty => [
                    Text(
                      'No events announced yet.',
                      style: t.bodyMedium?.copyWith(
                        color: NColors.textSecondary,
                      ),
                    ),
                  ],
                  AsyncData(:final value) => [
                    for (final e in value)
                      Padding(
                        padding: const EdgeInsets.only(bottom: NSpace.lg),
                        child: EventCard(event: e),
                      ),
                  ],
                  AsyncError() => [
                    Text(
                      'Couldn\'t load events.',
                      style: t.bodyMedium?.copyWith(color: NColors.danger),
                    ),
                  ],
                  _ => [const EventCardSkeleton()],
                },
              ],
            ),
          ),
        ],
      ),
    );
  }
}
