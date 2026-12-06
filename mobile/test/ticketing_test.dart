import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nightlife/core/auth/auth_controller.dart';
import 'package:nightlife/features/events/event.dart';
import 'package:nightlife/features/tickets/buy_tickets_sheet.dart';
import 'package:nightlife/features/tickets/ticketing.dart';
import 'package:nightlife/features/tickets/tickets_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo extends Mock implements TicketingRepository {}

class _SignedIn extends AuthController {
  @override
  Future<Me?> build() async =>
      const Me(id: 'u1', email: 'a@b.c', displayName: 'Ana', role: 'user');
}

Map<String, dynamic> _tierJson(
  String id, {
  num price = 100000,
  String status = 'on_sale',
  int available = 50,
}) => {
  'id': id,
  'eventId': 'e1',
  'name': 'General $id',
  'description': null,
  'price': price,
  'currency': 'PYG',
  'maxPerOrder': 4,
  'salesStart': null,
  'salesEnd': null,
  'available': available,
  'status': status,
};

Map<String, dynamic> _orderJson(String status, {num total = 105000}) => {
  'id': 'o1',
  'eventId': 'e1',
  'status': status,
  'currency': 'PYG',
  'subtotal': 100000,
  'fee': 5000,
  'total': total,
  'expiresAt': null,
  'paidAt': null,
  'items': <dynamic>[],
};

final _event = Event(
  id: 'e1',
  title: 'Warehouse Night',
  description: '',
  startsAt: DateTime(2030, 1, 1, 23),
  endsAt: DateTime(2030, 1, 2, 6),
  genres: const [],
  lineup: const [],
  priceFrom: 100000,
  currency: 'PYG',
);

void main() {
  setUpAll(() => registerFallbackValue(Uri()));

  group('models', () {
    test('tier limits selection to stock and per-order cap', () {
      expect(TicketTier.fromJson(_tierJson('a')).maxSelectable, 4);
      expect(
        TicketTier.fromJson(_tierJson('a', available: 2)).maxSelectable,
        2,
      );
      expect(
        TicketTier.fromJson(_tierJson('a', status: 'sold_out')).maxSelectable,
        0,
      );
      expect(
        TicketTier.fromJson(_tierJson('a', status: 'not_started')).status,
        TierStatus.notStarted,
      );
    });

    test('order and ticket parse', () {
      final o = Order.fromJson(_orderJson('paid'));
      expect(o.status, OrderStatus.paid);
      expect(o.total, 105000);
      final t = MyTicket.fromJson({
        'id': 't1',
        'code': 'abcdefghijklmnop',
        'status': 'valid',
        'checkedInAt': null,
        'tierName': 'GA',
        'eventId': 'e1',
        'eventTitle': 'Night',
        'startsAt': '2030-01-01T23:00:00.000Z',
        'endsAt': '2030-01-02T06:00:00.000Z',
        'coverImageUrl': null,
        'venueName': 'Club',
        'venueAddress': 'Street 1',
      });
      expect(t.isUsed, isFalse);
      expect(t.isPastAt(DateTime.utc(2031)), isTrue);
    });
  });

  group('TicketsCache', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('only returns tickets to the user who saved them', () async {
      final cache = TicketsCache();
      await cache.save('u1', [
        {'id': 't1'},
      ], DateTime(2030));
      expect((await cache.load('u1'))!.tickets, hasLength(1));
      expect(await cache.load('u2'), isNull);
      await cache.clear();
      expect(await cache.load('u1'), isNull);
    });
  });

  group('buying', () {
    late _Repo repo;
    late List<Uri> opened;

    Widget app() => ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_SignedIn.new),
        ticketingRepositoryProvider.overrideWithValue(repo),
        launchCheckoutProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
      child: MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(bottomNavigationBar: TicketsCta(event: _event)),
      ),
    );

    setUp(() {
      repo = _Repo();
      opened = [];
    });

    testWidgets('shows sold out when nothing is left', (tester) async {
      when(() => repo.tiers('e1')).thenAnswer(
        (_) async => [TicketTier.fromJson(_tierJson('a', status: 'sold_out'))],
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Sold out'), findsOneWidget);
    });

    testWidgets('pick, pay in browser, then see confirmation', (tester) async {
      when(() => repo.tiers('e1'))
          .thenAnswer((_) async => [TicketTier.fromJson(_tierJson('a'))]);
      when(() => repo.createOrder('e1', {'a': 1})).thenAnswer(
        (_) async => (
          order: Order.fromJson(_orderJson('pending')),
          checkoutUrl: 'https://checkout.test/o1',
        ),
      );
      var polls = 0;
      when(() => repo.order('o1')).thenAnswer(
        (_) async =>
            Order.fromJson(_orderJson(++polls > 1 ? 'paid' : 'pending')),
      );

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.textContaining('Get tickets · from'), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text('Choose tickets'), findsOneWidget);

      await tester.tap(find.byTooltip('Add one General a'));
      await tester.pump();
      await tester.tap(find.textContaining('Continue to payment'));
      await tester.pump();
      await tester.pump();
      expect(opened.single.toString(), 'https://checkout.test/o1');
      expect(find.text('Finish paying in the browser'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('You\'re in'), findsOneWidget);
    });

    testWidgets('cancel releases the hold', (tester) async {
      when(() => repo.tiers('e1'))
          .thenAnswer((_) async => [TicketTier.fromJson(_tierJson('a'))]);
      when(() => repo.createOrder('e1', {'a': 1})).thenAnswer(
        (_) async => (
          order: Order.fromJson(_orderJson('pending')),
          checkoutUrl: 'https://checkout.test/o1',
        ),
      );
      when(() => repo.cancel('o1')).thenAnswer((_) async {});

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add one General a'));
      await tester.pump();
      await tester.tap(find.textContaining('Continue to payment'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Cancel order'));
      await tester.pumpAndSettle();
      verify(() => repo.cancel('o1')).called(1);
      // Back to the picker with the selection kept.
      expect(find.textContaining('Continue to payment'), findsOneWidget);
    });
  });
}
