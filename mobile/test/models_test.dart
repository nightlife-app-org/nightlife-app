import 'package:flutter_test/flutter_test.dart';
import 'package:nightlife/core/format.dart';
import 'package:nightlife/features/events/event.dart';
import 'package:nightlife/features/venues/venue.dart';

void main() {
  group('Event.fromJson', () {
    final json = {
      'id': 'e1',
      'title': 'Opening Night',
      'description': '',
      'startsAt': '2026-12-06T02:00:00.000Z',
      'endsAt': '2026-12-06T08:00:00.000Z',
      'coverImageUrl': null,
      'genres': ['techno'],
      'lineup': ['DJ A'],
      'minAge': 18,
      'priceFrom': 50000,
      'currency': 'PYG',
      'venue': {
        'id': 'v1',
        'slug': 'club-lux',
        'name': 'Club LUX',
        'city': 'Asunción',
        'address': 'Av. 1',
        'latitude': -25.2,
        'longitude': -57.5,
      },
    };

    test('parses fields and venue', () {
      final e = Event.fromJson(json);
      expect(e.title, 'Opening Night');
      expect(e.priceFrom, 50000);
      expect(e.venue?.slug, 'club-lux');
      expect(e.genres, ['techno']);
    });

    test('knows when it is live', () {
      final e = Event.fromJson(json);
      expect(e.isLiveAt(DateTime.utc(2026, 12, 6, 3)), isTrue);
      expect(e.isLiveAt(DateTime.utc(2026, 12, 6, 8)), isFalse);
      expect(e.isLiveAt(DateTime.utc(2026, 12, 6, 1)), isFalse);
    });
  });

  test('Venue.fromJson parses hours and open state', () {
    final v = Venue.fromJson({
      'id': 'v1',
      'slug': 's',
      'name': 'N',
      'address': 'A',
      'city': 'C',
      'latitude': 1,
      'longitude': 2,
      'genres': <String>[],
      'minAge': 21,
      'openingHours': [
        {'dayOfWeek': 5, 'opensAt': '23:00', 'closesAt': '06:00'},
      ],
      'isOpenNow': true,
      'distanceMeters': 1500,
    });
    expect(v.minAge, 21);
    expect(v.openingHours.single.dayOfWeek, 5);
    expect(v.isOpenNow, isTrue);
    expect(Fmt.distance(v.distanceMeters), '1.5 km');
  });

  group('Fmt', () {
    final now = DateTime(2026, 12, 5, 20);
    test('eventTime uses relative days', () {
      expect(Fmt.eventTime(DateTime(2026, 12, 5, 23), now), 'Tonight · 23:00');
      expect(Fmt.eventTime(DateTime(2026, 12, 6, 23), now), 'Tomorrow · 23:00');
    });
    test('price drops decimals for whole amounts', () {
      expect(Fmt.price(null, null), 'Free entry');
      expect(Fmt.price(0, 'USD'), 'Free');
      expect(Fmt.price(20, 'USD'), r'From $20');
    });
  });
}
