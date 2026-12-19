import 'package:intl/intl.dart';

/// Locale-aware formatting (UX_SPEC §5.4). `id` uses "." for thousands and "," for decimals.
class Formats {
  Formats(this.locale);

  final String locale;

  bool get _isId => locale == 'id';

  String qty(num value) => NumberFormat.decimalPattern(locale).format(value.round());

  String decimal(num value, {int digits = 1}) =>
      NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: digits).format(value);

  String idr(num value) => _isId ? 'Rp ${qty(value)}' : 'IDR ${qty(value)}';

  /// Compact money: EN `IDR 1.3M`, ID `Rp 1,3 jt`. The full value goes to semantics labels.
  String idrCompact(num value) {
    final prefix = _isId ? 'Rp ' : 'IDR ';
    final units = _isId
        ? const [(1e9, ' M'), (1e6, ' jt'), (1e3, ' rb')]
        : const [(1e9, 'B'), (1e6, 'M'), (1e3, 'K')];
    for (final (size, suffix) in units) {
      if (value.abs() >= size) {
        final scaled = value / size;
        final compact = NumberFormat.decimalPattern(locale)
          ..maximumFractionDigits = scaled.abs() >= 100 ? 0 : 1;
        return '$prefix${compact.format(scaled)}$suffix';
      }
    }
    return idr(value);
  }

  String pct(num? value, {int digits = 1}) =>
      value == null ? '—' : '${decimal(value, digits: digits)} %';

  /// EN `Tue, 1 Dec` / ID `Sel, 1 Des`.
  String date(DateTime value) => DateFormat('EEE, d MMM', locale).format(value);

  String time(DateTime value) => DateFormat.Hm(locale).format(value.toLocal());

  String dateTime(DateTime value) => '${date(value.toLocal())} · ${time(value)}';

  String shortDate(DateTime value) => DateFormat('d MMM', locale).format(value);
}
