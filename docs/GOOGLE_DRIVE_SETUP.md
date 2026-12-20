# Google Drive backup setup (one time)

The app uses Google Sign-In with the `drive.file` permission: it can only see files it created
itself, in a Drive folder named **Zahi Food Coster Backups**. Nothing else in the Drive is read.

Google requires the app to be registered once in Google Cloud. Until this is done, the Drive
buttons show "Google Drive is not set up for this app yet". Phone backup (file) works without it.

## Steps (owner's Google account)
1. Open https://console.cloud.google.com and create a project, e.g. `Zahi Food Coster`.
2. **APIs & Services → Library** → enable **Google Drive API**.
3. **APIs & Services → OAuth consent screen**: User type *External*, app name *Zahi Food Coster*,
   support email, developer email. Add scope `.../auth/drive.file`. While in *Testing* mode, add
   the Gmail accounts that will use backup as **Test users** (up to 100).
4. **Credentials → Create credentials → OAuth client ID → Android**
   - Package name: `pk.zahitech.zahi_food_coster`
   - SHA-1: the SHA-1 of the key that signs the APK. It is printed in the GitHub Actions log
     step "Build APKs" (line `SHA1:`), or run `keytool -printcert -jarfile app.apk`.
   - Every different signing key (test key, Play Store key, Play App Signing key) needs its own
     Android client with its SHA-1.
5. (Optional, only if sign-in asks for it) **Create credentials → OAuth client ID → Web application**.
   Copy its client ID and add it as a repository **variable** `GOOGLE_SERVER_CLIENT_ID`
   (Settings → Secrets and variables → Actions → Variables). The build passes it to the app.
6. Rebuild the APK, open Backup & Restore → Backup to Google Drive, choose the Google account and allow.

No paid Google Cloud account is needed for this.
