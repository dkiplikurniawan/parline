/// Strict JSON parsing for API responses and mock fixtures.
///
/// Every field the API contract defines must be present (nullable fields as `null`), so the
/// contract test fails loudly when a fixture or response drifts from docs/API_CONTRACT.md.
typedef Json = Map<String, Object?>;

class JsonReader {
  JsonReader(this.json, [this.path = r'$']);

  factory JsonReader.root(Object? value, [String path = r'$']) {
    if (value is Map<String, Object?>) return JsonReader(value, path);
    throw FormatException('$path: expected an object, got ${value.runtimeType}');
  }

  final Json json;
  final String path;

  Never _fail(String key, String expected) {
    final actual = json.containsKey(key) ? json[key].runtimeType.toString() : 'missing';
    throw FormatException('$path.$key: expected $expected, got $actual');
  }

  Object? _require(String key) {
    if (!json.containsKey(key)) _fail(key, 'a value');
    return json[key];
  }

  String string(String key) {
    final value = _require(key);
    return value is String ? value : _fail(key, 'string');
  }

  String? stringOrNull(String key) {
    final value = _require(key);
    if (value == null || value is String) return value as String?;
    _fail(key, 'string or null');
  }

  int integer(String key) {
    final value = _require(key);
    return value is int ? value : _fail(key, 'integer');
  }

  int? integerOrNull(String key) {
    final value = _require(key);
    if (value == null || value is int) return value as int?;
    _fail(key, 'integer or null');
  }

  double number(String key) {
    final value = _require(key);
    return value is num ? value.toDouble() : _fail(key, 'number');
  }

  double? numberOrNull(String key) {
    final value = _require(key);
    if (value == null) return null;
    return value is num ? value.toDouble() : _fail(key, 'number or null');
  }

  bool boolean(String key) {
    final value = _require(key);
    return value is bool ? value : _fail(key, 'boolean');
  }

  DateTime dateTime(String key) => _parseDateTime(key, string(key));

  DateTime? dateTimeOrNull(String key) {
    final value = stringOrNull(key);
    return value == null ? null : _parseDateTime(key, value);
  }

  DateTime _parseDateTime(String key, String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null || !parsed.isUtc) _fail(key, 'ISO-8601 UTC timestamp');
    return parsed;
  }

  /// Business dates (`YYYY-MM-DD`) as a date-only value.
  DateTime date(String key) => _parseDate(key, string(key));

  DateTime? dateOrNull(String key) {
    final value = stringOrNull(key);
    return value == null ? null : _parseDate(key, value);
  }

  DateTime _parseDate(String key, String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match == null) _fail(key, 'YYYY-MM-DD date');
    return DateTime(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!));
  }

  T oneOf<T>(String key, Map<String, T> values) {
    final value = string(key);
    final result = values[value];
    return result ?? _fail(key, 'one of ${values.keys.join(', ')}');
  }

  T? oneOfOrNull<T>(String key, Map<String, T> values) {
    final value = stringOrNull(key);
    if (value == null) return null;
    return values[value] ?? _fail(key, 'one of ${values.keys.join(', ')} or null');
  }

  JsonReader object(String key) {
    final value = _require(key);
    return value is Map<String, Object?> ? JsonReader(value, '$path.$key') : _fail(key, 'object');
  }

  JsonReader? objectOrNull(String key) {
    final value = _require(key);
    if (value == null) return null;
    return value is Map<String, Object?> ? JsonReader(value, '$path.$key') : _fail(key, 'object');
  }

  Json raw(String key) => object(key).json;

  List<T> list<T>(String key, T Function(JsonReader) parse) {
    final value = _require(key);
    if (value is! List<Object?>) _fail(key, 'array');
    return [
      for (var i = 0; i < value.length; i++) parse(JsonReader.root(value[i], '$path.$key[$i]')),
    ];
  }

  List<T>? listOrNull<T>(String key, T Function(JsonReader) parse) =>
      _require(key) == null ? null : list(key, parse);

  List<double> numbers(String key) {
    final value = _require(key);
    if (value is! List<Object?>) _fail(key, 'array of numbers');
    return [
      for (final element in value)
        element is num ? element.toDouble() : _fail(key, 'array of numbers'),
    ];
  }

  List<double>? numbersOrNull(String key) => _require(key) == null ? null : numbers(key);
}

/// Formats a date as the API's `YYYY-MM-DD`.
String isoDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';
