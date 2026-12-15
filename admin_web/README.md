# FAST FIX Admin

From admin_web run flutter pub get, flutter test, then
flutter build web --release --no-web-resources-cdn.
On macOS run ./FAST\ FIX\ Admin.command to serve build/web on loopback port 8741.
Only deploy build/web if hosting separately. Never serve the project root.

Access requires a Supabase email/password account with a UUID in ff_admins.
The initial owner is bound to the verified production UUID in the migration.
Never grant this role by email or public signup. The browser holds sessions in memory.
Use a unique password for each new manager and share it privately.
The last valid day is inclusive in Asia/Yangon. A disabled shop stays disabled
after renewal until explicitly reopened. Active includes expiring soon.
Only online operations are subject to shop restrictions. Existing offline
ledgers are separate. The app checks state approximately every 12 seconds
while active and connected. Changes are logged in ff_admin_log.

## Remote controls in 1.4

Changes to the appearance apply to all stores. App name, compressed logo,
color preset, corner radius and announcement are public presentation data.
The foreground mobile client checks every 30 seconds and caches the latest
settings. The Android launcher name and icon are packaged separately.
Online feature flags govern writes, team management, and full backup. They
do not redact previously visible records. As before, the offline ledger
is independent. An administrator block on a member is independent of the
store manager's enabled setting. Changing a subscription never changes
the store's manual pause. Free has no expiry. Trial and subscription use
a last valid Yangon calendar day. Collect payment separately before
activating paid access. There is no automated billing.

## Subscription payments (Android 1.6.0 and later)

Set the total fee in MMK for 30, 90 and 365 days. Zero hides that
duration. Add the receiving wallet names and phone numbers, then save.
These settings are shared across online shops. They are visible to
signed-in managers, including managers renewing an expired shop.

A manager chooses a duration and a recipient, transfers funds outside the
app, attaches a screenshot and submits. A stale configuration is rejected.
If payment was already made, reconcile it manually before requesting any
new transfer. Each ticket keeps its original price and recipient. Verify
the transaction reference and amount in the receiving wallet before
approval. A screenshot alone does not establish settlement.

The ff_transfers table stores proof separately from shop backups. Only
the admin proof endpoint returns images. Withdrawal, rejection and
approval retain the proof record. No automatic retention cutoff is set.
Older pending tickets without an image require withdrawal or rejection
and resubmission using the original transfer proof.
