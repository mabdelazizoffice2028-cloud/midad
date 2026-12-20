/// Central configuration for Midad (مداد).
///
/// The owner's name lives here — and only here in Dart code — so it can be
/// changed in one place. It is shown on the Home greeting and in
/// Settings / About. User-facing copy lives in `core/strings/app_strings.dart`;
/// the Android launcher label is set separately in
/// `android/app/src/main/AndroidManifest.xml` (`android:label="مداد"`).
class AppConfig {
  AppConfig._();

  /// Owner of this personal library app.
  static const String ownerName = 'مصطفى أبو العيون عبد الودود';

  /// Short greeting name derived from [ownerName] (first word).
  static String get ownerFirstName => ownerName.split(' ').first;

  /// App version (keep in sync with `version:` in pubspec.yaml).
  static const String version = '1.1.0';

  /// Android application id / package name.
  static const String packageName = 'com.mustafa.midad';
}
