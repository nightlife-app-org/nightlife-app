import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightlife/features/events/event.dart';
import 'package:nightlife/features/events/events_repository.dart';
import 'package:nightlife/features/events/tonight_screen.dart';

Event _event(String id, String title, {required DateTime start}) => Event(
  id: id,
  title: title,
  description: '',
  startsAt: start,
  endsAt: start.add(const Duration(hours: 6)),
  genres: const ['techno'],
  lineup: const [],
  priceFrom: 20,
  currency: 'USD',
);

Widget _app(
  List<Event> tonight, {
  List<Event> upcoming = const [],
  DateTime? cachedAt,
}) => ProviderScope(
  overrides: [
    tonightEventsProvider.overrideWith(
      (ref) async => TonightFeed(tonight, cachedAt: cachedAt),
    ),
    upcomingEventsProvider.overrideWith((ref) async => upcoming),
  ],
  child: MaterialApp(theme: ThemeData.dark(), home: const TonightScreen()),
);

void main() {
  testWidgets('shows tonight and coming-up events', (tester) async {
    final now = DateTime.now();
    await tester.pumpWidget(
      _app(
        [
          _event(
            '1',
            'Warehouse Rave',
            start: now.add(const Duration(hours: 1)),
          ),
        ],
        upcoming: [
          _event('2', 'Sunday Sunset', start: now.add(const Duration(days: 3))),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Warehouse Rave'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Coming up'), 300);
    expect(find.text('Coming up'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sunday Sunset'), 300);
    expect(find.text('Sunday Sunset'), findsOneWidget);
  });

  testWidgets('shows a live badge for running events', (tester) async {
    final now = DateTime.now();
    await tester.pumpWidget(
      _app([
        _event(
          '1',
          'Happening Now',
          start: now.subtract(const Duration(hours: 1)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('LIVE NOW'), findsOneWidget);
  });

  testWidgets('flags a feed served from the offline cache', (tester) async {
    final now = DateTime.now();
    await tester.pumpWidget(
      _app([
        _event('1', 'Cached Party', start: now.add(const Duration(hours: 2))),
      ], cachedAt: now.subtract(const Duration(hours: 1))),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('You\'re offline'), findsOneWidget);
    expect(find.text('Cached Party'), findsOneWidget);
  });

  testWidgets('shows an empty state on a quiet night', (tester) async {
    await tester.pumpWidget(_app(const []));
    await tester.pumpAndSettle();
    expect(find.text('Quiet night'), findsOneWidget);
  });
}
