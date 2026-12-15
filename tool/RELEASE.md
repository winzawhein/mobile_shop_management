# Android releases (inactive local template)

The app checks the public winzawhein/mobile_shop_management GitHub Releases feed at startup and every five minutes in the foreground. Android users open the downloaded APK and confirm installation. Install the signed 1.8.0 bootstrap once on older phones. There is no background push service.

Activation requires separate owner approval. Review the mobile source and public branding before publication. Protect main and workflow edits. Configure FAST_FIX_KEYSTORE_BASE64 (base64 of the existing phone-shop PKCS12) and FAST_FIX_KEY_PASSWORD in Actions secrets. Never commit the signing files or passwords. Enable Actions and allow release writes. Place tool/android-release.yml under .github/workflows/ on main with the matching Flutter sources, tests, tool scripts and lockfile. Run the workflow manually for the initial release and code-only changes. Verify the first release and upgrade on a test phone before rollout.

Scheduled runs check the public Supabase name and logo every 15 minutes. A new brand snapshot triggers a build. Keep the latest GitHub release reserved for Android with mobile-shop.apk and update.json. Do not remove prior releases or reuse build numbers. Disable the workflow to pause publication.
