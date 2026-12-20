# Zahi Food Coster

Restaurant food costing and profit analysis app by **Zahi Tech** (0301-8820444).
First client: Lounge Food Café. Built for restaurants, cafés, bakeries, pizza shops and fast food.

- Flutter + Dart, SQLite, works fully offline, Android
- English + Urdu (right-to-left), dark and light mode, PKR
- Exact decimal money math (no floating point)

## Features
- Ingredients with purchase price, units, packet/box sizes, usable quantity (yield), price history
- Recipes with sub-recipes (e.g. Pizza Sauce inside Chicken Pizza), circular-reference protection
- Packaging and other direct costs (labour, electricity, gas, overheads)
- Food cost %, suggested price for target %, gross contribution (not net profit)
- Batch calculator, Pizza costing (Small / Medium / Large, editable), Wastage & yield calculator
- Price impact: every price change records affected recipes with old and new cost
- Historical snapshots so old reports never change silently
- 11 reports with date / category / recipe filters, PDF, Excel, print, WhatsApp share
- Multiple separate business profiles
- Backup: phone file (save/share/restore) and Google Drive

## Docs
- [User guide](docs/USER_GUIDE.md)
- [Build instructions](docs/BUILD.md)
- [Database schema](docs/DATABASE.md)
- [Backup and restore](docs/BACKUP_RESTORE.md)
- [Google Drive setup](docs/GOOGLE_DRIVE_SETUP.md)
- [Development progress](PROGRESS.md)
