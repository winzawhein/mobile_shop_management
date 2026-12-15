# FAST FIX Mobile Shop

The Android client uses Flutter widgets throughout. The Burmese screens are in
lib/main.dart, screens.dart, forms.dart and account.dart. Local transactions
and reports run in ledger.dart. ShopServices handles SQLite, secure device
settings, HTTPS and file access. Android platform integration handles previous
installations and sends a Flutter-rendered receipt to the system print dialog.

The Supabase Edge Function validates changes with supabase/functions/fast-fix/domain.mjs. Keep this in sync with server/domain.cjs for the legacy tests.
When changing transaction rules, update and test both implementations.
Reports retain the existing definition of net profit (sales and delivered
repairs minus cost and expenses). Other income contributes to income only.

## Build and run

```sh
flutter pub get
flutter run
flutter analyze
flutter test
node --test test/*.test.cjs
```

Debug builds use `com.phoneyone.shop.debug` so they can be installed alongside
the original Android app. To upgrade an existing installation, set
`FAST_FIX_KEYSTORE` and `FAST_FIX_KEY_PASSWORD` in the build environment and
build a release with the original FAST FIX signing key. Do not commit either
secret.

```sh
flutter build apk --release
```

The release uses the original `com.phoneyone.shop` package ID and SQLite
filename and schema. On first launch it imports the original device PIN,
store mode and any readable encrypted cloud session. Upgrading keeps the
local ledger and photo tables. If the old session cannot be read, sign in
again with the same store account.

## Supabase setup

Use a dedicated Supabase project. The client no longer connects to the old Node
server. Local SQLite records stay on this device. The online shop starts empty.
Do not switch production workflows until any required data migration is verified.

1. From this project directory, sign into Supabase CLI using your own browser.
   Review the linked project and migration before applying.

   ```sh
   supabase login
   supabase link --project-ref YOUR_PROJECT_REF
   supabase db push
   supabase functions deploy fast-fix
   ```

2. Disable public signups for this staff-only project. Create the owner under
   Authentication > Users with a confirmed email. Run supabase/owner.sql once
   in the SQL Editor after replacing REPLACE_WITH_OWNER_EMAIL. Enable phone
   authentication if using phone passwords and enter numbers with country codes.
3. Default builds use the FAST FIX project URL and publishable key in lib/main.dart.
   Use flutter run or flutter build apk --release with signing configured.
   For another store deployment, override both values with
   --dart-define-from-file=supabase.local.json. Never include admin secrets.
4. Verify owner login and create a staff user. Verify a test sale with a JPEG,
   stock updates on a second phone within 12 seconds, restricted costs, photo
   review and account disabling. Cloud mode needs connectivity. Offline mode
   is a separate ledger, with no queued upload.

The function checks the user token with Supabase Auth on every request.
Only the Edge Function uses the project service role. Keep the ff-proof
bucket private and do not add public storage policies. Ledger writes use
revision checks and per-user retry IDs. Photos are uploaded before commit,
so interrupted requests may leave unreferenced private files.
