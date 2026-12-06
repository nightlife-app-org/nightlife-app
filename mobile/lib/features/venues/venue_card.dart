import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/cover_image.dart';
import 'venue.dart';

class VenueCard extends StatelessWidget {
  const VenueCard({super.key, required this.venue});
  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final open = venue.isOpenNow;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/venues/${venue.slug}'),
        child: Padding(
          padding: const EdgeInsets.all(NSpace.md),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.all(NRadius.sm),
                child: SizedBox.square(
                  dimension: 72,
                  child: CoverImage(url: venue.coverImageUrl, gradient: false),
                ),
              ),
              const SizedBox(width: NSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      venue.name,
                      style: t.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        venue.genres.take(2).join(', '),
                        Fmt.distance(venue.distanceMeters),
                      ].where((s) => s.isNotEmpty).join(' · '),
                      style: t.bodySmall?.copyWith(
                        color: NColors.textSecondary,
                      ),
                    ),
                    if (open != null) ...[
                      const SizedBox(height: NSpace.xs),
                      Text(
                        open ? 'Open now' : 'Closed',
                        style: t.labelMedium?.copyWith(
                          color: open ? NColors.success : NColors.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: NColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
