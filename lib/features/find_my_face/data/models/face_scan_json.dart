/// Lenient JSON readers shared by Find My Face models.
abstract final class FaceScanJson {
  static Map<String, dynamic> map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  static List<Object?> list(Object? value) => value is List ? value : const [];

  static String string(Object? value, [String fallback = '']) =>
      value == null ? fallback : value.toString();

  static String? nullableString(Object? value) {
    final s = value?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  static int integer(Object? value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static double number(Object? value, [double fallback = 0]) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static bool boolean(Object? value) =>
      value == true || value?.toString().toLowerCase() == 'true';
}
