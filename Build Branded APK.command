#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/development/flutter/bin:$PATH"
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
export FAST_FIX_KEYSTORE="$PWD/../mobile_shop_management/work/signing/phone-shop.p12"
test -f "$FAST_FIX_KEYSTORE"
FAST_FIX_KEY_PASSWORD="$(cat ../mobile_shop_management/work/signing/password.txt)"
export FAST_FIX_KEY_PASSWORD
tools="$HOME/Library/Android/sdk/build-tools/36.0.0"
dart tool/brand.dart
(cd android && ./gradlew --offline --no-watch-fs -Pkotlin.compiler.execution.strategy=in-process "-Pandroid.aapt2FromMavenOverride=$tools/aapt2" -Ptarget-platform=android-arm64 -Ptarget=lib/main.dart -Pbase-application-name=android.app.Application -Ptree-shake-icons=true :app:assembleRelease)
apk=build/app/outputs/apk/release/app-release.apk
"$tools/apksigner" verify --print-certs "$apk" | grep 'SHA-256'
"$tools/aapt2" dump badging "$apk" | grep -E '^(package:|application-label:)'
echo "$PWD/$apk"
