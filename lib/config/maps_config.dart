/// Build-time configuration for Maps.
///
/// Product best-practice:
/// - Do NOT ask users to input API keys.
/// - Inject the key at build time (CI/CD) via --dart-define,
///   and set the Android/iOS native keys via their respective config.
///
/// Build command example:
///   flutter run --dart-define=GOOGLE_MAPS_API_KEY=YOUR_KEY
///
/// In release, keep the key restricted to your app's package + SHA-1.
class MapsConfig {
  MapsConfig._();

  /// Google Maps API key used for HTTP APIs (Geocoding/Places/Directions).
  ///
  /// Note: The map widget itself reads the key from native config
  /// (AndroidManifest / Info.plist) and does NOT use this field.
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
  );

  static bool get hasKey => googleMapsApiKey.trim().isNotEmpty;
}
