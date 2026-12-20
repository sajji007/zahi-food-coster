import 'package:decimal/decimal.dart';
import 'package:intl/intl.dart';

/// Decimal helpers. All money and quantities in the app use [Decimal]
/// (never double) so financial results are exact.
class M {
  static final Decimal zero = Decimal.zero;
  static final Decimal one = Decimal.one;
  static final Decimal hundred = Decimal.fromInt(100);

  /// Internal precision for divisions (unit costs can be tiny: Rs/gram).
  static const int scale = 10;

  static Decimal d(Object? v) {
    if (v == null) return Decimal.zero;
    if (v is Decimal) return v;
    if (v is int) return Decimal.fromInt(v);
    final s = v.toString().trim().replaceAll(',', '');
    if (s.isEmpty) return Decimal.zero;
    return Decimal.parse(s);
  }

  /// Parses user input. Returns null when the text is empty or not a number.
  static Decimal? tryParse(String? s) {
    if (s == null) return null;
    final t = s.trim().replaceAll(',', '');
    if (t.isEmpty) return null;
    return Decimal.tryParse(t);
  }

  /// Safe division. Returns null when dividing by zero.
  static Decimal? div(Decimal a, Decimal b) {
    if (b == Decimal.zero) return null;
    return (a / b).toDecimal(scaleOnInfinitePrecision: scale);
  }

  static Decimal pct(Decimal part, Decimal whole) => div(part * hundred, whole) ?? Decimal.zero;

  static Decimal round(Decimal v, [int places = 2]) => v.round(scale: places);

  static String _fmt(Decimal v, int places) {
    final r = v.round(scale: places);
    final neg = r < Decimal.zero;
    final s = r.abs().toStringAsFixed(places);
    final parts = s.split('.');
    final intPart = NumberFormat('#,##0', 'en_US').format(BigInt.parse(parts[0]).toInt());
    final out = places > 0 ? '$intPart.${parts[1]}' : intPart;
    return neg ? '-$out' : out;
  }

  /// "Rs. 1,234.50"
  static String rs(Decimal? v, {int places = 2, String symbol = 'Rs.'}) => v == null ? '—' : '$symbol ${_fmt(v, places)}';

  /// Small unit costs like Rs 0.0042 / g need more places.
  static String unitRs(Decimal? v, {String symbol = 'Rs.'}) {
    if (v == null) return '—';
    final places = v.abs() < Decimal.one ? 4 : 2;
    return '$symbol ${_fmt(v, places)}';
  }

  static String num(Decimal? v, {int places = 3}) {
    if (v == null) return '—';
    var s = _fmt(v, places);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    return s;
  }

  static String percent(Decimal? v) => v == null ? '—' : '${_fmt(v, 2)}%';

  /// Storage form (plain string, no grouping).
  static String store(Decimal v) => v.toString();
}
