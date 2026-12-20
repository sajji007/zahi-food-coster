# Backup and restore

A backup is one `.zfc` file (JSON) that contains **everything**: all business profiles,
ingredients, unit sizes, purchase/price history, packaging, recipes with items, packaging and
extra costs, pizza sizes and flavours, cost snapshots, price changes with impacts, wastage
records, activity, settings, and recipe/ingredient pictures.

## Make a backup
Menu → Backup & Restore
- **Save backup file to phone**: choose a folder (e.g. Downloads).
- **Share backup file**: send to WhatsApp, Gmail or another phone.
- **Backup to Google Drive**: saved in the Drive folder "Zahi Food Coster Backups"
  (needs the one-time [Google Drive setup](GOOGLE_DRIVE_SETUP.md)).

## Restore
- **Restore from backup file** or **Restore from Google Drive** → pick a backup.
- The app first checks the file (right app, not damaged, not from a newer app version) and shows
  its date and counts.
- After you confirm, ALL current data is replaced by the backup in one database transaction.
  If anything fails, the old data stays as it was.

## Tips
- Make a backup before changing phone, uninstalling the app, or restoring an older backup.
- Data is stored inside the app on the phone and survives closing the app and restarting the phone.
  Uninstalling the app deletes it, so back up first.
