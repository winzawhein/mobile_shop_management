# FAST FIX Mobile Shop

The Android client uses Flutter widgets throughout. The Burmese screens are in
lib/main.dart, screens.dart, forms.dart and account.dart. Local transactions
and reports run in ledger.dart. ShopServices handles SQLite, secure device
settings, HTTPS and file access. Android platform integration handles previous
installations and sends a Flutter-rendered receipt to the system print dialog.

The optional backend uses server/domain.cjs for its independent validation.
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

## Sync

Existing installations of the Node.js HTTPS server can continue to use the same
API. The server is also included under `server/`. Start with Node.js 24 or newer
and set `PHONE_SHOP_DATABASE` to a durable, private SQLite database path. Use the original database and deployment
settings for an existing store. For a new store, provide the password through
the `PHONE_SHOP_OWNER_PASSWORD` environment variable, then run:

```sh
node server/create-owner.cjs 'owner@example.com' 'Owner name' 'Store name'
unset PHONE_SHOP_OWNER_PASSWORD
node server/server.cjs
```

Put the server behind your HTTPS endpoint. Use the server URL and owner/staff
credentials in the app. The standalone Android workflow is available without
a server.
