import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/saved_store.dart';
import '../theme/tokens.dart';

class SaveButton extends ConsumerWidget {
  const SaveButton.venue(this.id, {super.key}) : isVenue = true;
  const SaveButton.event(this.id, {super.key}) : isVenue = false;

  final String id;
  final bool isVenue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedProvider).value;
    final on = isVenue
        ? (saved?.venues.contains(id) ?? false)
        : (saved?.events.contains(id) ?? false);
    final ctrl = ref.read(savedProvider.notifier);
    return IconButton.filledTonal(
      tooltip: on ? 'Remove from saved' : 'Save',
      onPressed: () => isVenue ? ctrl.toggleVenue(id) : ctrl.toggleEvent(id),
      icon: Icon(
        on ? Icons.favorite : Icons.favorite_border,
        color: on ? NColors.accent : NColors.textPrimary,
      ),
    );
  }
}
