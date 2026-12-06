import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key, this.label = 'LIVE NOW'});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: NSpace.sm, vertical: 3),
    decoration: BoxDecoration(
      color: NColors.live.withValues(alpha: 0.16),
      border: Border.all(color: NColors.live),
      borderRadius: const BorderRadius.all(NRadius.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.circle, size: 7, color: NColors.live),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: NColors.live,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ],
    ),
  );
}

class TagChip extends StatelessWidget {
  const TagChip(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: const BoxDecoration(
      color: NColors.surfaceHigh,
      borderRadius: BorderRadius.all(NRadius.pill),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: NColors.textSecondary),
    ),
  );
}
