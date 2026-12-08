#!/usr/bin/env bash
# One-time setup after cloning: generates the android/ios/web platform folders,
# adds camera/microphone permissions, app icons, and runs the analyzer.
# Safe to re-run.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "▸ Flutter $(flutter --version | head -1)"

# 1. Platform folders (keeps lib/, pubspec.yaml and assets untouched)
flutter create --org com.sbnapps --project-name cheerie --platforms android,ios,web . >/dev/null
rm -f test/widget_test.dart   # template test refers to a counter app

# 2. Android: permissions + minSdk 23 (WebRTC / recorder need it)
MANIFEST=android/app/src/main/AndroidManifest.xml
for perm in INTERNET CAMERA RECORD_AUDIO MODIFY_AUDIO_SETTINGS; do
  grep -q "android.permission.$perm\"" "$MANIFEST" || \
    perl -0pi -e "s#<application#<uses-permission android:name=\"android.permission.$perm\"/>\n    <application#" "$MANIFEST"
done
perl -pi -e 's/android:label="cheerie"/android:label="Cheerie"/' "$MANIFEST"
# UPI and WhatsApp deep links need package visibility on Android 11+
grep -q '<queries>' "$MANIFEST" && ! grep -q 'scheme="upi"' "$MANIFEST" && \
  perl -0pi -e 's#<queries>#<queries>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="upi"/></intent>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>#' "$MANIFEST"
for G in android/app/build.gradle.kts android/app/build.gradle; do
  [ -f "$G" ] || continue
  sed -i.bak -E 's/minSdk( =|) flutter\.minSdkVersion/minSdk\1 23/' "$G" && rm -f "$G.bak"
done

# 3. iOS: usage strings, app name, platform 13
PLIST=ios/Runner/Info.plist
add_plist() { /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$PLIST" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :$1 $2" "$PLIST"; }
if [ -x /usr/libexec/PlistBuddy ]; then
  add_plist NSCameraUsageDescription "Cheerie uses the camera to scan your Aadhaar QR code."
  add_plist NSMicrophoneUsageDescription "Cheerie uses the microphone so organisers can speak live during draws."
  add_plist NSPhotoLibraryUsageDescription "Cheerie lets you pick a photo of your Aadhaar card."
  add_plist CFBundleDisplayName "Cheerie"
  /usr/libexec/PlistBuddy -c "Delete :LSApplicationQueriesSchemes" "$PLIST" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :LSApplicationQueriesSchemes array" "$PLIST"
  i=0; for s in upi whatsapp https; do /usr/libexec/PlistBuddy -c "Add :LSApplicationQueriesSchemes:$i string $s" "$PLIST"; i=$((i+1)); done
  /usr/libexec/PlistBuddy -c "Add :UIBackgroundModes array" "$PLIST" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add :UIBackgroundModes:0 string audio" "$PLIST" 2>/dev/null || true
fi
if [ -f ios/Podfile ]; then
  sed -i.bak -E "s/^# platform :ios, '[0-9.]+'/platform :ios, '13.0'/" ios/Podfile && rm -f ios/Podfile.bak
fi

# 4. Web: title and description
sed -i.bak 's#<title>cheerie</title>#<title>Cheerie</title>#; s#content="A new Flutter project."#content="Cheerie — chit funds with live draws."#' web/index.html && rm -f web/index.html.bak
sed -i.bak 's/"name": "cheerie"/"name": "Cheerie"/; s/"short_name": "cheerie"/"short_name": "Cheerie"/' web/manifest.json && rm -f web/manifest.json.bak

# 5. Packages, icons, analyzer
flutter pub get
dart run flutter_launcher_icons
flutter analyze || true

echo
echo "✓ Ready. Try:"
echo "  flutter run -d chrome          # web"
echo "  flutter run                    # connected Android / iOS device"
echo "  flutter build web --release    # static site in build/web"
