# Development progress – Zahi Food Coster

Last update: 2026-12-20

## Status
| Phase | State |
|---|---|
| 1. Project setup, database, design system | Done |
| 2. Dashboard, ingredient management | Done |
| 3. Recipe costing, batch calculator | Done |
| 4. Pizza costing, wastage, packaging | Done |
| 5. Food cost / profit analysis, reports, export | Done |
| 6. Backup and restore (file + Google Drive) | Code done; Drive needs one-time Google Cloud setup (docs/GOOGLE_DRIVE_SETUP.md) |
| 8. Quick Cost Calculator (v1.0.1, DB v2) | Done: manual rows, saved list per business, search, share, in backups |
| 7. Testing, bug fixing, release | Automated tests pass in CI; APK built by GitHub Actions; phone testing by owner pending |

## Code map
- `lib/core/money.dart` – Decimal helpers and formatting
- `lib/core/units.dart` – units and conversion (g / ml / pc base; packet/box/bottle/custom per item)
- `lib/core/costing.dart` – costing engine (ingredient cost, yield, recipes, sub-recipes, cycles, packaging, extras, food cost analysis, batch scaling, wastage, price impact). No database code.
- `lib/data/db.dart` – SQLite schema + migrations (schema v1)
- `lib/data/repo.dart` – all data access, business scoped; price change → impacts + snapshots
- `lib/data/reports.dart` – 11 reports; `lib/data/export.dart` – PDF (DejaVu font) and Excel
- `lib/data/backup.dart` – JSON backup/restore with validation; `lib/data/drive_backup.dart` – Google Drive
- `lib/ui/...` – theme (navy + orange), screens, widgets; `lib/l10n/strings.dart` – English/Urdu
- `lib/core/quick_cost.dart`, `lib/ui/screens/quick_cost_screen.dart` – Quick Cost Calculator
- `test/` – costing_test (25), repo_test (8), export_test (4), quick_cost_test (5), widget_test (3) = 45 tests

## Automated tests cover
Ingredient creation, price updates and history, unit conversion, cost per gram, recipe totals,
food cost %, selling price, batch scaling, nested recipes, circular references, wastage/yield,
packaging, pizza sizes, price impact, historical snapshots, PDF export, Excel export, backup,
restore + validation, multi-business separation, database restart persistence, app start + main
screens + Urdu RTL, quick cost calculator (rows, totals, save), database upgrade v1→v2, old backup restore.

## Not yet done / next
- Owner to install the test APK and test on the phone (nothing has been tested on a real phone yet).
- Google Drive: needs the one-time Google Cloud setup, then test on phone.
- Final release signing key for Play Store (docs/BUILD.md → secrets).
- Urdu: main labels translated; some detail texts still English.
- Licensing/subscriptions: architecture ready (business profiles, settings table), no activation in v1.
