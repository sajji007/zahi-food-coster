import 'package:decimal/decimal.dart';

enum Dim { mass, volume, count }

class UnitDef {
  final String code;
  final String label;
  final Dim? dim; // null = needs per-item conversion (packet, box, ...)
  final Decimal factor; // to base unit of [dim]
  const UnitDef(this.code, this.label, this.dim, this.factor);
  bool get isStandard => dim != null;
}

/// Unit system. Base units: gram (mass), millilitre (volume), piece (count).
/// Packet, box, bottle and custom units have NO standard size: each
/// ingredient defines how much one of them holds.
class Units {
  static final Map<String, UnitDef> std = {
    'kg': UnitDef('kg', 'KG', Dim.mass, Decimal.fromInt(1000)),
    'g': UnitDef('g', 'Gram', Dim.mass, Decimal.one),
    'l': UnitDef('l', 'Litre', Dim.volume, Decimal.fromInt(1000)),
    'ml': UnitDef('ml', 'ML', Dim.volume, Decimal.one),
    'pc': UnitDef('pc', 'Piece', Dim.count, Decimal.one),
    'dozen': UnitDef('dozen', 'Dozen', Dim.count, Decimal.fromInt(12)),
    'packet': UnitDef('packet', 'Packet', null, Decimal.one),
    'box': UnitDef('box', 'Box', null, Decimal.one),
    'bottle': UnitDef('bottle', 'Bottle', null, Decimal.one),
  };

  static const baseUnits = ['g', 'ml', 'pc'];
  static const allCodes = ['kg', 'g', 'l', 'ml', 'pc', 'dozen', 'packet', 'box', 'bottle'];

  static String label(String code) => std[code]?.label ?? code;
  static String short(String code) {
    switch (code) {
      case 'kg':
        return 'kg';
      case 'g':
        return 'g';
      case 'l':
        return 'L';
      case 'ml':
        return 'ml';
      case 'pc':
        return 'pc';
      default:
        return std[code]?.label ?? code;
    }
  }

  static Dim? dimOf(String code) => std[code]?.dim;

  static String baseOf(Dim d) => d == Dim.mass
      ? 'g'
      : d == Dim.volume
      ? 'ml'
      : 'pc';

  static Dim dimOfBase(String base) => base == 'g'
      ? Dim.mass
      : base == 'ml'
      ? Dim.volume
      : Dim.count;

  /// Converts [qty] of [unit] into [baseUnit] ('g', 'ml' or 'pc').
  /// [conversions] are item specific: unit code -> how many base units one holds.
  /// Item-specific conversions win over standard ones. Returns null when
  /// there is no way to convert (the caller must show a warning).
  static Decimal? toBase(Decimal qty, String unit, String baseUnit, [Map<String, Decimal> conversions = const {}]) {
    final c = conversions[unit];
    if (c != null) return qty * c;
    final def = std[unit];
    if (def == null || def.dim == null) return null;
    if (def.dim != dimOfBase(baseUnit)) return null;
    return qty * def.factor;
  }

  /// Units a recipe line may use for an item with [baseUnit] and [conversions].
  static List<String> usableUnits(String baseUnit, Map<String, Decimal> conversions) {
    final d = dimOfBase(baseUnit);
    final out = <String>[
      for (final u in allCodes)
        if (std[u]!.dim == d) u,
    ];
    for (final k in conversions.keys) {
      if (!out.contains(k)) out.add(k);
    }
    return out;
  }
}
