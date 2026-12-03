# Tolk for iOS and Android

Both keyboards run on-device using the phonetic rules exported from `portable/build.py`. The system keyboard picker switches between Tolk and the other installed keyboards. Inside Tolk, **РУ / LAT** switches transliteration, **123** opens digits and symbols, and the haptics control toggles key feedback. In Russian mode, `'` produces ь and `''` produces ъ.

## iOS

Run `xcodegen generate --spec mobile/ios/project.yml` and open `mobile/ios/Tolk.xcodeproj`. The **Tolk** scheme builds the containing app and its keyboard extension. Device installation requires signing both targets with the same Apple development team. Add Tolk under Settings → General → Keyboard → Keyboards → Add New Keyboard. Full Access is disabled. The containing app includes a visual keyboard preview.

## Android

With JDK 17, Gradle 9.1 and Android SDK 36 available, run `gradle -p mobile/android :app:assembleDebug`. The APK is at `mobile/android/app/build/outputs/apk/debug/app-debug.apk`. Use the app to open the keyboard settings, enable Tolk, and select it in the system keyboard picker.

Run `python3 mobile/generate-rules.py` when the portable phonetic rules change.
