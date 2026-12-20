import 'package:decimal/decimal.dart';

import 'costing.dart';

/// Quick Cost Calculator sheet: an item name and typed prices of its
/// ingredients (no units, no ingredient list needed).
class QuickLine {
  String name;
  Decimal? amount; // null = price not typed yet
  QuickLine({this.name = '', this.amount});
}

class QuickCost {
  int? id;
  int businessId;
  String name;
  Decimal? sellingPrice;
  String notes;
  List<QuickLine> lines;
  DateTime? updatedAt;
  QuickCost({this.id, required this.businessId, this.name = '', this.sellingPrice, this.notes = '', List<QuickLine>? lines, this.updatedAt})
    : lines = lines ?? [];

  /// Rows that have a price.
  List<QuickLine> get priced => [
    for (final l in lines)
      if (l.amount != null) l,
  ];

  /// Rows with a name but no price yet (shown as a warning, never counted as zero silently).
  List<QuickLine> get missing => [
    for (final l in lines)
      if (l.amount == null && l.name.trim().isNotEmpty) l,
  ];

  bool get hasNegative => lines.any((l) => l.amount != null && l.amount! < Decimal.zero);

  Decimal get total => priced.fold(Decimal.zero, (a, l) => a + l.amount!);

  FoodCostAnalysis analysis(Decimal? targetPct) =>
      FoodCostAnalysis.compute(foodCost: total, sellingPrice: sellingPrice, targetPct: targetPct);
}
