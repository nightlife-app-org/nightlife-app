import 'package:flutter/foundation.dart';

/// Build-time config. Override with:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com
abstract final class AppConfig {
  static const _fromEnv = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_fromEnv.isNotEmpty) return _fromEnv;
    // Android emulators reach the host machine at 10.0.2.2.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  /// Raster tile template for the map. The OpenStreetMap default is for
  /// development only; production should use a hosted provider with a dark
  /// style (for example Mapbox or Stadia) via --dart-define=MAP_TILE_URL=...
  static const mapTileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  /// Set when the tile URL points at a style that is already dark, so the
  /// app does not darken it again.
  static const mapTilesAreDark = bool.fromEnvironment('MAP_TILES_DARK');

  static const mapAttribution = String.fromEnvironment(
    'MAP_ATTRIBUTION',
    defaultValue: 'OpenStreetMap contributors',
  );

  /// Where the map opens without a location fix. Launch city is still an
  /// open decision; this is the seed data's city (Asunción).
  static const defaultLat = -25.2867;
  static const defaultLng = -57.6470;

  /// Web demo build: the app answers its own API calls with sample data,
  /// so it runs with no server (see core/demo/demo_api.dart).
  static const demoMode = bool.fromEnvironment('DEMO_MODE');

  /// Error tracking is off unless a DSN is provided at build time.
  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );
}
