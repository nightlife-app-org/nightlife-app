import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/cover_image.dart';
import '../../core/widgets/states.dart';
import 'event.dart';

/// Full-bleed, photo-led card used in the Tonight feed.
class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event, this.now});

  final Event event;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final clock = now ?? DateTime.now();
    final live = event.isLiveAt(clock);
    return Semantics(
      button: true,
      label:
          '${event.title} at ${event.venue?.name ?? ''}, '
          '${Fmt.eventTime(event.startsAt, clock)}',
      child: ClipRRect(
        borderRadius: const BorderRadius.all(NRadius.lg),
        child: Material(
          color: NColors.surface,
          child: InkWell(
            onTap: () => context.push('/events/${event.id}'),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CoverImage(url: event.coverImageUrl),
                  if (live)
                    const Positioned(
                      top: NSpace.md,
                      left: NSpace.md,
                      child: LiveBadge(),
                    ),
                  Positioned(
                    left: NSpace.lg,
                    right: NSpace.lg,
                    bottom: NSpace.lg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Fmt.eventTime(event.startsAt, clock).toUpperCase(),
                          style: t.labelMedium?.copyWith(
                            color: live ? NColors.live : NColors.accent,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: NSpace.xs),
                        Text(
                          event.title,
                          style: t.headlineSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: NSpace.xs),
                        Text(
                          [
                            event.venue?.name,
                            Fmt.price(event.priceFrom, event.currency),
                          ].whereType<String>().join(' · '),
                          style: t.bodyMedium?.copyWith(
                            color: NColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EventCardSkeleton extends StatelessWidget {
  const EventCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const AspectRatio(
    aspectRatio: 4 / 3,
    child: SkeletonBox(height: double.infinity, radius: NRadius.lg),
  );
}
