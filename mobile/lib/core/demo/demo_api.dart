import 'dart:math';

import 'package:dio/dio.dart';

/// An in-memory stand-in for the API, used by the web demo build
/// (`--dart-define=DEMO_MODE=true`). It answers the browse, sign-in and
/// free-ticket calls with sample data so the app can be shown without a
/// server. Nothing leaves the browser.
class DemoInterceptor extends Interceptor {
  DemoInterceptor() : _data = _DemoData(DateTime.now());

  final _DemoData _data;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final path = options.path;
    final q = options.queryParameters;
    final body = options.data is Map
        ? Map<String, dynamic>.from(options.data as Map)
        : const <String, dynamic>{};
    final seg = path.split('/').where((s) => s.isNotEmpty).toList();
    final method = options.method.toUpperCase();

    Response<dynamic> ok(Object? data, [int status = 200]) =>
        Response(requestOptions: options, data: data, statusCode: status);

    Never fail(int status, String message) => throw DioException.badResponse(
      statusCode: status,
      requestOptions: options,
      response: Response(
        requestOptions: options,
        statusCode: status,
        data: {'statusCode': status, 'message': message},
      ),
    );

    try {
      final Object? data = switch ((method, seg)) {
        ('GET', ['venues']) => {'items': _data.venues(q), 'nextCursor': null},
        ('GET', ['venues', 'mine']) =>
          _data.signedIn
              ? fail(403, 'Venue tools are not part of the demo.')
              : fail(401, 'Sign in first.'),
        ('GET', ['venues', final id]) =>
          _data.venue(id) ?? fail(404, 'Not found'),
        ('GET', ['events']) => {'items': _data.events(q), 'nextCursor': null},
        ('GET', ['events', final id]) =>
          _data.event(id) ?? fail(404, 'Not found'),
        ('GET', ['events', final id, 'tiers']) => _data.tiers(id),
        ('POST', ['auth', 'login'] || ['auth', 'register']) => _data.signIn(
          body,
        ),
        ('POST', ['auth', 'refresh']) => _data.tokens,
        ('POST', ['auth', 'logout']) => _data.signOut(),
        ('GET', ['me']) =>
          _data.signedIn ? _data.me : fail(401, 'Sign in first.'),
        ('GET', ['me', 'tickets']) =>
          _data.signedIn ? _data.tickets : fail(401, 'Sign in first.'),
        ('POST', ['orders']) =>
          _data.order(body) ??
              fail(
                400,
                'Paid tickets are off in the demo. Pick the free guest list.',
              ),
        _ => fail(503, 'This part of the app needs the live server.'),
      };
      handler.resolve(ok(data), true);
    } on DioException catch (e) {
      handler.reject(e, true);
    }
  }
}

class _DemoData {
  _DemoData(this.now) {
    _build();
  }

  final DateTime now;
  final _venues = <Map<String, dynamic>>[];
  final _events = <Map<String, dynamic>>[];
  final _tiers = <String, List<Map<String, dynamic>>>{};
  final tickets = <Map<String, dynamic>>[];
  Map<String, dynamic>? _me;

  bool get signedIn => _me != null;
  Map<String, dynamic> get me => _me!;
  Map<String, dynamic> get tokens => {
    'accessToken': 'demo-access',
    'refreshToken': 'demo-refresh',
  };

  static const _seed = [
    (
      'club-lux',
      'Club LUX',
      ['house', 'techno'],
      'Premier nightclub with world-class DJs and a VIP mezzanine.',
      'Av. Mariscal López 1234',
      -25.2637,
      -57.5759,
      '23:00',
      '06:00',
    ),
    (
      'neon-nights',
      'Neon Nights',
      ['techno', 'electro'],
      'Warehouse-style electronic club with an immersive light rig.',
      'Av. España 567',
      -25.2808,
      -57.6394,
      '22:30',
      '05:30',
    ),
    (
      'rooftop-paradise',
      'Rooftop Paradise',
      ['reggaeton', 'pop'],
      'Open-air rooftop with city views and sunset sessions.',
      'Av. Aviadores del Chaco 890',
      -25.2913,
      -57.6083,
      '20:00',
      '04:00',
    ),
    (
      'la-cueva',
      'La Cueva',
      ['latin', 'cumbia'],
      'Low-ceilinged basement bar where the dance floor fills by midnight.',
      'Calle Palma 321',
      -25.2822,
      -57.6352,
      '22:00',
      '05:00',
    ),
    (
      'deep-room',
      'Deep Room',
      ['house', 'disco'],
      'Intimate listening room with a hand-built sound system.',
      'Av. Santa Teresa 2100',
      -25.2759,
      -57.5698,
      '23:30',
      '06:00',
    ),
    (
      'terraza-sur',
      'Terraza Sur',
      ['pop', 'reggaeton'],
      'Garden terrace with cocktails, a big screen and a late crowd.',
      'Av. Mcal. Estigarribia 1500',
      -25.2955,
      -57.6205,
      '19:00',
      '03:00',
    ),
  ];

  static const _titles = ['Opening Night', 'Saturday Session', 'Late Edition'];
  static const _djs = [
    'Lumi',
    'Kairo',
    'Valen B2B Nico',
    'Sofía Mar',
    'Den Haag Collective',
    'Rufo',
    'Mía Ortiz',
    'Otto Kraus',
  ];

  void _build() {
    final rnd = Random(7);
    for (final (i, v) in _seed.indexed) {
      final (slug, name, genres, desc, address, lat, lng, opens, closes) = v;
      final venue = <String, dynamic>{
        'id': 'v$i',
        'slug': slug,
        'name': name,
        'description': desc,
        'address': address,
        'city': 'Asunción',
        'latitude': lat,
        'longitude': lng,
        'genres': genres,
        'minAge': 18,
        'coverImageUrl': 'asset://assets/demo/$slug.jpg',
        'instagramHandle': slug.replaceAll('-', ''),
        'dressCode': i.isEven ? 'Smart casual' : null,
        'isOpenNow': i.isEven,
        'openingHours': [
          for (final d in [4, 5, 6])
            {'dayOfWeek': d, 'opensAt': opens, 'closesAt': closes},
        ],
      };
      _venues.add(venue);

      for (var d = 0; d < 3; d++) {
        // Tonight for half the venues, then every couple of days.
        final day = d * 2 + (i.isOdd && d > 0 ? 1 : 0);
        final start = DateTime(now.year, now.month, now.day + day, 22 + i % 2);
        final id = 'e$i$d';
        final price = 40000 + 10000 * ((i + d) % 4);
        _events.add({
          'id': id,
          'title': '$name ${_titles[d]}',
          'description':
              '$desc A night of ${genres.join(' and ')} from doors '
              'to close. Guest list free before 00:30.',
          'startsAt': start.toUtc().toIso8601String(),
          'endsAt': start
              .add(const Duration(hours: 6))
              .toUtc()
              .toIso8601String(),
          'coverImageUrl': 'asset://assets/demo/$slug.jpg',
          'genres': genres,
          'lineup': [
            _djs[(i + d) % _djs.length],
            _djs[(i * 3 + d + 1) % _djs.length],
          ],
          'minAge': 18,
          'priceFrom': 0,
          'currency': 'PYG',
          'venue': {
            'id': venue['id'],
            'slug': slug,
            'name': name,
            'city': 'Asunción',
            'address': address,
            'latitude': lat,
            'longitude': lng,
          },
        });
        _tiers[id] = [
          {
            'id': '$id-guest',
            'name': 'Guest list',
            'description': 'Free entry before 00:30.',
            'price': 0,
            'currency': 'PYG',
            'maxPerOrder': 2,
            'available': 20 + rnd.nextInt(60),
            'status': 'on_sale',
          },
          {
            'id': '$id-ga',
            'name': 'General admission',
            'description': 'Entry all night.',
            'price': price,
            'currency': 'PYG',
            'maxPerOrder': 6,
            'available': 100 + rnd.nextInt(200),
            'status': 'on_sale',
          },
          {
            'id': '$id-vip',
            'name': 'VIP mezzanine',
            'description': 'Reserved area and a welcome drink.',
            'price': price * 3,
            'currency': 'PYG',
            'maxPerOrder': 4,
            'available': 0,
            'status': 'sold_out',
          },
        ];
      }
    }
  }

  List<Map<String, dynamic>> venues(Map<String, dynamic> q) {
    final text = (q['q'] as String? ?? '').toLowerCase();
    final genres = (q['genres'] as String? ?? '')
        .split(',')
        .where((g) => g.isNotEmpty)
        .toSet();
    final lat = (q['lat'] as num?)?.toDouble();
    final lng = (q['lng'] as num?)?.toDouble();
    final out = [
      for (final v in _venues)
        if ((text.isEmpty ||
                (v['name'] as String).toLowerCase().contains(text) ||
                (v['description'] as String).toLowerCase().contains(text)) &&
            (genres.isEmpty || (v['genres'] as List).any(genres.contains)))
          {
            ...v,
            if (lat != null && lng != null)
              'distanceMeters': _meters(
                lat,
                lng,
                v['latitude'] as double,
                v['longitude'] as double,
              ),
          },
    ];
    if (lat != null) {
      out.sort(
        (a, b) =>
            (a['distanceMeters'] as int).compareTo(b['distanceMeters'] as int),
      );
    }
    return out;
  }

  Map<String, dynamic>? venue(String idOrSlug) => _venues
      .where((v) => v['id'] == idOrSlug || v['slug'] == idOrSlug)
      .firstOrNull;

  List<Map<String, dynamic>> events(Map<String, dynamic> q) {
    final from = DateTime.tryParse(q['from'] as String? ?? '');
    final to = DateTime.tryParse(q['to'] as String? ?? '');
    final venueId = q['venueId'] as String?;
    final genres = (q['genres'] as String? ?? '')
        .split(',')
        .where((g) => g.isNotEmpty)
        .toSet();
    final nowUtc = DateTime.now().toUtc();
    final out =
        [
          for (final e in _events)
            if (_inRange(e, from ?? nowUtc, to) &&
                (venueId == null || (e['venue'] as Map)['id'] == venueId) &&
                (genres.isEmpty || (e['genres'] as List).any(genres.contains)))
              e,
        ]..sort(
          (a, b) =>
              (a['startsAt'] as String).compareTo(b['startsAt'] as String),
        );
    return out;
  }

  bool _inRange(Map<String, dynamic> e, DateTime from, DateTime? to) {
    final starts = DateTime.parse(e['startsAt'] as String);
    final ends = DateTime.parse(e['endsAt'] as String);
    return ends.isAfter(from) && (to == null || starts.isBefore(to));
  }

  Map<String, dynamic>? event(String id) =>
      _events.where((e) => e['id'] == id).firstOrNull;

  List<Map<String, dynamic>> tiers(String eventId) => _tiers[eventId] ?? [];

  Map<String, dynamic> signIn(Map<String, dynamic> body) {
    final email = (body['email'] as String?)?.trim();
    _me = {
      'id': 'demo-user',
      'email': (email == null || email.isEmpty) ? 'guest@demo.app' : email,
      'displayName':
          body['displayName'] as String? ??
          (email?.split('@').first ?? 'Guest'),
      'role': 'user',
    };
    return tokens;
  }

  Object? signOut() {
    _me = null;
    tickets.clear();
    return null;
  }

  /// Free tiers only: paid checkout needs Stripe and the live server.
  Map<String, dynamic>? order(Map<String, dynamic> body) {
    final event = this.event(body['eventId'] as String? ?? '');
    if (event == null) return null;
    final items = [
      for (final i in body['items'] as List? ?? const []) i as Map,
    ];
    final tiers = _tiers[event['id']]!;
    var count = 0;
    for (final item in items) {
      final tier = tiers.firstWhere((t) => t['id'] == item['tierId']);
      if ((tier['price'] as num) > 0) return null;
      final qty = item['quantity'] as int;
      tier['available'] = (tier['available'] as int) - qty;
      for (var n = 0; n < qty; n++) {
        count++;
        final venue = event['venue'] as Map;
        tickets.add({
          'id': 't${tickets.length}',
          'code': 'DEMO-${event['id']}-${tickets.length}-${now.millisecond}',
          'status': 'valid',
          'tierName': tier['name'],
          'eventId': event['id'],
          'eventTitle': event['title'],
          'startsAt': event['startsAt'],
          'endsAt': event['endsAt'],
          'venueName': venue['name'],
          'venueAddress': venue['address'],
          'coverImageUrl': event['coverImageUrl'],
        });
      }
    }
    if (count == 0) return null;
    return {
      'order': {
        'id': 'o${tickets.length}',
        'status': 'paid',
        'currency': 'PYG',
        'subtotal': 0,
        'fee': 0,
        'total': 0,
      },
      'checkoutUrl': null,
    };
  }

  static int _meters(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000.0;
    double rad(double d) => d * pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final a =
        pow(sin(dLat / 2), 2) +
        cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(dLng / 2), 2);
    return (2 * r * asin(sqrt(a))).round();
  }
}
