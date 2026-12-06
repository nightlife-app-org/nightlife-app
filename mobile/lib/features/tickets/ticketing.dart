import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import 'tickets_cache.dart';

enum TierStatus { onSale, soldOut, notStarted, ended }

class TicketTier {
  const TicketTier({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.currency,
    required this.maxPerOrder,
    required this.available,
    required this.status,
    this.salesStart,
  });

  factory TicketTier.fromJson(Map<String, dynamic> json) => TicketTier(
    id: json['id'] as String,
    name: json['name'] as String,
    description: (json['description'] as String?) ?? '',
    price: (json['price'] as num).toDouble(),
    currency: json['currency'] as String,
    maxPerOrder: json['maxPerOrder'] as int,
    available: json['available'] as int,
    status: switch (json['status']) {
      'on_sale' => TierStatus.onSale,
      'sold_out' => TierStatus.soldOut,
      'not_started' => TierStatus.notStarted,
      _ => TierStatus.ended,
    },
    salesStart: switch (json['salesStart']) {
      final String s => DateTime.parse(s).toLocal(),
      _ => null,
    },
  );

  final String id;
  final String name;
  final String description;
  final double price;
  final String currency;
  final int maxPerOrder;
  final int available;
  final TierStatus status;
  final DateTime? salesStart;

  /// Most a buyer can pick right now.
  int get maxSelectable => status == TierStatus.onSale
      ? (available < maxPerOrder ? available : maxPerOrder)
      : 0;
}

enum OrderStatus { pending, paid, expired, cancelled, refunded }

class Order {
  const Order({
    required this.id,
    required this.status,
    required this.currency,
    required this.subtotal,
    required this.fee,
    required this.total,
  });

  factory Order.fromJson(Map<String, dynamic> json) => Order(
    id: json['id'] as String,
    status: OrderStatus.values.firstWhere(
      (s) => s.name == json['status'],
      orElse: () => OrderStatus.cancelled,
    ),
    currency: json['currency'] as String,
    subtotal: (json['subtotal'] as num).toDouble(),
    fee: (json['fee'] as num).toDouble(),
    total: (json['total'] as num).toDouble(),
  );

  final String id;
  final OrderStatus status;
  final String currency;
  final double subtotal;
  final double fee;
  final double total;
}

class MyTicket {
  const MyTicket({
    required this.id,
    required this.code,
    required this.status,
    required this.tierName,
    required this.eventId,
    required this.eventTitle,
    required this.startsAt,
    required this.endsAt,
    required this.venueName,
    required this.venueAddress,
    this.coverImageUrl,
    this.checkedInAt,
  });

  factory MyTicket.fromJson(Map<String, dynamic> json) => MyTicket(
    id: json['id'] as String,
    code: json['code'] as String,
    status: json['status'] as String,
    tierName: json['tierName'] as String,
    eventId: json['eventId'] as String,
    eventTitle: json['eventTitle'] as String,
    startsAt: DateTime.parse(json['startsAt'] as String).toLocal(),
    endsAt: DateTime.parse(json['endsAt'] as String).toLocal(),
    venueName: json['venueName'] as String,
    venueAddress: json['venueAddress'] as String,
    coverImageUrl: json['coverImageUrl'] as String?,
    checkedInAt: switch (json['checkedInAt']) {
      final String s => DateTime.parse(s).toLocal(),
      _ => null,
    },
  );

  final String id;

  /// What the QR code encodes; the door scanner sends it to check-in.
  final String code;
  final String status;
  final String tierName;
  final String eventId;
  final String eventTitle;
  final DateTime startsAt;
  final DateTime endsAt;
  final String venueName;
  final String venueAddress;
  final String? coverImageUrl;
  final DateTime? checkedInAt;

  bool get isUsed => checkedInAt != null;
  bool isPastAt(DateTime now) => endsAt.isBefore(now);
}

class TicketingRepository {
  TicketingRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<List<TicketTier>> tiers(String eventId) => _call(() async {
    final res = await _dio.get<List<dynamic>>('/events/$eventId/tiers');
    return [
      for (final t in res.data!) TicketTier.fromJson(t as Map<String, dynamic>),
    ];
  });

  /// Creates an order. For paid tickets [checkoutUrl] is the Stripe page to
  /// open; for free tickets the order is already paid.
  Future<({Order order, String? checkoutUrl})> createOrder(
    String eventId,
    Map<String, int> quantities,
  ) => _call(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/orders',
      data: {
        'eventId': eventId,
        'items': [
          for (final MapEntry(:key, :value) in quantities.entries)
            if (value > 0) {'tierId': key, 'quantity': value},
        ],
      },
    );
    return (
      order: Order.fromJson(res.data!['order'] as Map<String, dynamic>),
      checkoutUrl: res.data!['checkoutUrl'] as String?,
    );
  });

  Future<Order> order(String id) => _call(() async {
    final res = await _dio.get<Map<String, dynamic>>('/orders/$id');
    return Order.fromJson(res.data!);
  });

  Future<void> cancel(String id) =>
      _call(() => _dio.post<void>('/orders/$id/cancel'));

  Future<List<Map<String, dynamic>>> myTicketsJson() => _call(() async {
    final res = await _dio.get<List<dynamic>>('/me/tickets');
    return [for (final t in res.data!) t as Map<String, dynamic>];
  });
}

final ticketingRepositoryProvider = Provider(
  (ref) => TicketingRepository(ref.watch(dioProvider)),
);

final eventTiersProvider = FutureProvider.autoDispose
    .family<List<TicketTier>, String>(
      (ref, eventId) => ref.watch(ticketingRepositoryProvider).tiers(eventId),
    );

class MyTickets {
  const MyTickets(this.tickets, {this.cachedAt});
  final List<MyTicket> tickets;

  /// Set when offline and showing the copy saved on this device.
  final DateTime? cachedAt;
}

final ticketsCacheProvider = Provider((ref) => TicketsCache());

/// The signed-in user's tickets. Saved on device after every successful
/// load so they still open at a door with no signal. `null` when signed out.
final myTicketsProvider = FutureProvider.autoDispose<MyTickets?>((ref) async {
  final me = await ref.watch(authControllerProvider.future);
  final cache = ref.watch(ticketsCacheProvider);
  if (me == null) {
    await cache.clear();
    return null;
  }
  try {
    final raw = await ref.watch(ticketingRepositoryProvider).myTicketsJson();
    await cache.save(me.id, raw, DateTime.now());
    return MyTickets(raw.map(MyTicket.fromJson).toList());
  } on ApiException catch (e) {
    if (e.statusCode != null) rethrow;
    final cached = await cache.load(me.id);
    if (cached == null) rethrow;
    return MyTickets(
      cached.tickets.map(MyTicket.fromJson).toList(),
      cachedAt: cached.savedAt,
    );
  }
});
