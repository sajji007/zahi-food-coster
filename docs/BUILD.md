# Build instructions

## Automatic (GitHub Actions)
Every push to `main` runs `.github/workflows/build.yml`:
1. `flutter analyze` and `flutter test` (all automated tests)
2. Builds `release` and `debug` APKs
3. Publishes them on the repository's **Releases** page as "Zahi Food Coster test build N"

Flutter version: 3.50.3 (stable), Java 17.

### Signing
- Without secrets, APKs are signed with a build key that GitHub keeps in its cache, so each new
  test build installs as an update over the previous one. If the cache is ever cleared (not used
  for 7 days), the next build gets a new key and the old app must be uninstalled once
  (make a backup first).
- For Play Store / final release, add these repository secrets (Settings → Secrets and variables → Actions):
  `ZFC_KEYSTORE_B64` (base64 of the .jks file), `ZFC_KEYSTORE_PASSWORD`, `ZFC_KEY_ALIAS`, `ZFC_KEY_PASSWORD`.
  Never commit the keystore to the repository.

## Local build
```
flutter pub get
flutter test
flutter build apk --release
```
Optional Google Drive web client id: `--dart-define=GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com`
Local release signing: create `android/key.properties` (ignored by git) with
`storeFile`, `storePassword`, `keyAlias`, `keyPassword`.
