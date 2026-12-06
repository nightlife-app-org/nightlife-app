class EventVenue {
  const EventVenue({
    required this.id,
    required this.slug,
    required this.name,
    required this.city,
    required this.address,
    this.latitude,
    this.longitude,
  });

  factory EventVenue.fromJson(Map<String, dynamic> j) => EventVenue(
    id: j['id'] as String,
    slug: j['slug'] as String,
    name: j['name'] as String,
    city: j['city'] as String,
    address: j['address'] as String,
    latitude: (j['latitude'] as num?)?.toDouble(),
    longitude: (j['longitude'] as num?)?.toDouble(),
  );

  final String id;
  final String slug;
  final String name;
  final String city;
  final String address;
  final double? latitude;
  final double? longitude;
}

class Event {
  const Event({
    required this.id,
    required this.title,
    required this.description,
    required this.startsAt,
    required this.endsAt,
    required this.genres,
    required this.lineup,
    this.coverImageUrl,
    this.minAge,
    this.priceFrom,
    this.currency,
    this.venue,
  });

  factory Event.fromJson(Map<String, dynamic> j) => Event(
    id: j['id'] as String,
    title: j['title'] as String,
    description: (j['description'] as String?) ?? '',
    startsAt: DateTime.parse(j['startsAt'] as String).toLocal(),
    endsAt: DateTime.parse(j['endsAt'] as String).toLocal(),
    coverImageUrl: j['coverImageUrl'] as String?,
    genres: List<String>.from(j['genres'] as List<dynamic>? ?? const []),
    lineup: List<String>.from(j['lineup'] as List<dynamic>? ?? const []),
    minAge: j['minAge'] as int?,
    priceFrom: (j['priceFrom'] as num?)?.toDouble(),
    currency: j['currency'] as String?,
    venue: j['venue'] == null
        ? null
        : EventVenue.fromJson(j['venue'] as Map<String, dynamic>),
  );

  final String id;
  final String title;
  final String description;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? coverImageUrl;
  final List<String> genres;
  final List<String> lineup;
  final int? minAge;
  final double? priceFrom;
  final String? currency;
  final EventVenue? venue;

  bool isLiveAt(DateTime now) =>
      !now.isBefore(startsAt) && now.isBefore(endsAt);
}
