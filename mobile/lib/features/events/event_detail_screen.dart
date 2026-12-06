import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/cover_image.dart';
import '../../core/widgets/save_button.dart';
import '../../core/widgets/states.dart';
import 'event.dart';
import 'events_repository.dart';

class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = ref.watch(eventProvider(id));
    return switch (event) {
      AsyncData(:final value) => _EventView(event: value),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(),
        body: ErrorState(
          error: error,
          onRetry: () => ref.invalidate(eventProvider(id)),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _EventView extends StatelessWidget {
  const _EventView({required this.event});
  final Event event;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final now = DateTime.now();
    final venue = event.venue;
    final timeRange =
        '${DateFormat.MMMMEEEEd().format(event.startsAt)}\n'
        '${DateFormat.Hm().format(event.startsAt)} – ${DateFormat.Hm().format(event.endsAt)}';

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 320,
            actions: [
              SaveButton.event(event.id),
              const SizedBox(width: NSpace.sm),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: CoverImage(url: event.coverImageUrl),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(NSpace.lg),
            sliver: SliverList.list(
              children: [
                if (event.isLiveAt(now)) ...[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: LiveBadge(),
                  ),
                  const SizedBox(height: NSpace.md),
                ],
                Text(event.title, style: t.headlineMedium),
                const SizedBox(height: NSpace.lg),
                _InfoRow(icon: Icons.schedule, text: timeRange),
                if (venue != null)
                  _InfoRow(
                    icon: Icons.place_outlined,
                    text: '${venue.name}\n${venue.address}, ${venue.city}',
                    onTap: () => context.push('/venues/${venue.slug}'),
                  ),
                _InfoRow(
                  icon: Icons.confirmation_number_outlined,
                  text: Fmt.price(event.priceFrom, event.currency),
                ),
                if (event.minAge != null)
                  _InfoRow(
                    icon: Icons.badge_outlined,
                    text: '${event.minAge}+ · ID required',
                  ),
                if (event.genres.isNotEmpty) ...[
                  const SizedBox(height: NSpace.md),
                  Wrap(
                    spacing: NSpace.sm,
                    runSpacing: NSpace.sm,
                    children: [for (final g in event.genres) TagChip(g)],
                  ),
                ],
                if (event.lineup.isNotEmpty) ...[
                  const SizedBox(height: NSpace.xl),
                  Text('Line-up', style: t.titleLarge),
                  const SizedBox(height: NSpace.sm),
                  for (final artist in event.lineup)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: NSpace.xs),
                      child: Text(artist, style: t.titleMedium),
                    ),
                ],
                if (event.description.isNotEmpty) ...[
                  const SizedBox(height: NSpace.xl),
                  Text('About', style: t.titleLarge),
                  const SizedBox(height: NSpace.sm),
                  Text(
                    event.description,
                    style: t.bodyLarge?.copyWith(color: NColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 96),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(NSpace.lg),
        child: FilledButton(
          // Ticket checkout (Stripe) lands in roadmap phase 3.
          onPressed: null,
          child: Text(
            'Tickets on sale soon · ${Fmt.price(event.priceFrom, event.currency)}',
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text, this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: const BorderRadius.all(NRadius.sm),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: NSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: NColors.accent, size: 22),
          const SizedBox(width: NSpace.md),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
          ),
          if (onTap != null)
            const Icon(Icons.chevron_right, color: NColors.textMuted),
        ],
      ),
    ),
  );
}
