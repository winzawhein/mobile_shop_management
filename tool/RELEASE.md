# Android releases

The app checks the public winzawhein/mobile_shop_management GitHub Releases feed at startup and every five minutes in the foreground. Android users open the downloaded APK and confirm installation. Install the signed 1.8.0 bootstrap once on older phones. There is no background push service.

The active workflow is .github/workflows/android-release.yml on main. Restrict workflow edits to trusted maintainers. Signing uses repository secrets FAST_FIX_KEYSTORE_BASE64 and FAST_FIX_KEY_PASSWORD. Never commit signing files or passwords. Run Android brand release manually with force enabled for code-only changes. Verify the first release and upgrade on a test phone before rollout.

Scheduled runs check the public Supabase name and logo every 15 minutes. A new brand snapshot triggers a build. Keep the latest GitHub release reserved for Android with mobile-shop.apk and update.json. Do not remove prior releases or reuse build numbers. Disable the workflow to pause publication.
