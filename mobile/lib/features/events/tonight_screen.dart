import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/states.dart';
import 'event.dart';
import 'event_card.dart';
import 'events_repository.dart';

/// Home tab: answers "where do I go tonight?" in one scroll.
class TonightScreen extends ConsumerWidget {
  const TonightScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tonight = ref.watch(tonightEventsProvider);
    final upcoming = ref.watch(upcomingEventsProvider);
    final t = Theme.of(context).textTheme;

    Future<void> refresh() async {
      ref
        ..invalidate(tonightEventsProvider)
        ..invalidate(upcomingEventsProvider);
      await ref.read(tonightEventsProvider.future);
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: refresh,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              floating: true,
              title: Text('Tonight', style: t.headlineMedium),
            ),
            ...switch (tonight) {
              AsyncData(:final value) when value.isEmpty => [
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: NSpace.xl),
                    child: EmptyState(
                      icon: Icons.nights_stay_outlined,
                      title: 'Quiet night',
                      message: 'Nothing is on tonight yet. Check what\'s coming up below.',
                    ),
                  ),
                ),
              ],
              AsyncData(:final value) => [_list(value)],
              AsyncError(:final error) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorState(error: error, onRetry: refresh),
                ),
              ],
              _ => [
                SliverPadding(
                  padding: const EdgeInsets.all(NSpace.lg),
                  sliver: SliverList.separated(
                    itemCount: 3,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: NSpace.lg),
                    itemBuilder: (_, _) => const EventCardSkeleton(),
                  ),
                ),
              ],
            },
            if (upcoming case AsyncData(:final value)
                when value.isNotEmpty) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  NSpace.lg,
                  NSpace.xl,
                  NSpace.lg,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: Text('Coming up', style: t.titleLarge),
                ),
              ),
              _list(value),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: NSpace.xxl)),
          ],
        ),
      ),
    );
  }

  Widget _list(List<Event> events) => SliverPadding(
    padding: const EdgeInsets.all(NSpace.lg),
    sliver: SliverList.separated(
      itemCount: events.length,
      separatorBuilder: (_, _) => const SizedBox(height: NSpace.lg),
      itemBuilder: (_, i) => EventCard(event: events[i]),
    ),
  );
}
