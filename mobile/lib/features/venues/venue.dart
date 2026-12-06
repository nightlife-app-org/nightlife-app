class OpeningWindow {
  const OpeningWindow({
    required this.dayOfWeek,
    required this.opensAt,
    required this.closesAt,
  });

  factory OpeningWindow.fromJson(Map<String, dynamic> j) => OpeningWindow(
    dayOfWeek: j['dayOfWeek'] as int,
    opensAt: j['opensAt'] as String,
    closesAt: j['closesAt'] as String,
  );

  /// 0 = Sunday.
  final int dayOfWeek;
  final String opensAt;
  final String closesAt;
}

class Venue {
  const Venue({
    required this.id,
    required this.slug,
    required this.name,
    required this.description,
    required this.address,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.genres,
    required this.minAge,
    required this.openingHours,
    this.coverImageUrl,
    this.dressCode,
    this.instagramHandle,
    this.websiteUrl,
    this.phone,
    this.isOpenNow,
    this.distanceMeters,
  });

  factory Venue.fromJson(Map<String, dynamic> j) => Venue(
    id: j['id'] as String,
    slug: j['slug'] as String,
    name: j['name'] as String,
    description: (j['description'] as String?) ?? '',
    address: j['address'] as String,
    city: j['city'] as String,
    latitude: (j['latitude'] as num).toDouble(),
    longitude: (j['longitude'] as num).toDouble(),
    genres: List<String>.from(j['genres'] as List<dynamic>? ?? const []),
    minAge: (j['minAge'] as int?) ?? 18,
    openingHours: [
      for (final h in (j['openingHours'] as List<dynamic>? ?? const []))
        OpeningWindow.fromJson(h as Map<String, dynamic>),
    ],
    coverImageUrl: j['coverImageUrl'] as String?,
    dressCode: j['dressCode'] as String?,
    instagramHandle: j['instagramHandle'] as String?,
    websiteUrl: j['websiteUrl'] as String?,
    phone: j['phone'] as String?,
    isOpenNow: j['isOpenNow'] as bool?,
    distanceMeters: j['distanceMeters'] as int?,
  );

  final String id;
  final String slug;
  final String name;
  final String description;
  final String address;
  final String city;
  final double latitude;
  final double longitude;
  final List<String> genres;
  final int minAge;
  final List<OpeningWindow> openingHours;
  final String? coverImageUrl;
  final String? dressCode;
  final String? instagramHandle;
  final String? websiteUrl;
  final String? phone;
  final bool? isOpenNow;
  final int? distanceMeters;
}
