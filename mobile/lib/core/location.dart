import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

class LatLngPoint {
  const LatLngPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

enum LocationFailure { serviceOff, denied, deniedForever }

class LocationUnavailable implements Exception {
  const LocationUnavailable(this.reason);
  final LocationFailure reason;

  @override
  String toString() => switch (reason) {
    LocationFailure.serviceOff =>
      'Turn on location services to see what\'s near you.',
    LocationFailure.denied => 'Location permission was not granted.',
    LocationFailure.deniedForever =>
      'Location is blocked for this app. You can allow it in Settings.',
  };
}

/// Asks for location only when the user taps "Near me" (in context), and
/// prefers a fast, coarse fix: venues are compared at block level, not metres.
class LocationService {
  Future<LatLngPoint> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationUnavailable(LocationFailure.serviceOff);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationUnavailable(LocationFailure.deniedForever);
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      throw const LocationUnavailable(LocationFailure.denied);
    }
    final last = await Geolocator.getLastKnownPosition();
    final pos =
        last ??
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 10),
          ),
        );
    return LatLngPoint(pos.latitude, pos.longitude);
  }
}

final locationServiceProvider = Provider((ref) => LocationService());
