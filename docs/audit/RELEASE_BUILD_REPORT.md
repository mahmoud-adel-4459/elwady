# Release Build Report

## Build

| Item | Value |
|---|---|
| Flutter / AGP / Gradle / Kotlin | 3.47.7 / 8.11.1 / 8.14.3 / 2.2.21 |
| Application id | `com.alwady.butchery` (can be overridden with `ANDROID_APPLICATION_ID`) |
| Version | `1.0.0+2`. **Increase the build number in `pubspec.yaml` before each Play upload.** |
| compileSdk / targetSdk / minSdk | 36 / **36** / 24 (Flutter default, needed by `flutter_secure_storage`) |
| R8 minify and resource shrinking | Enabled for release |
| APK | `build/app/outputs/flutter-apk/app-release.apk`, **57.4 MB** universal (debug was 105.4 MiB) |
| AAB | `build/app/outputs/bundle/release/app-release.aab`, **56.0 MB**, signed with the production upload key (2026-12-01). Google Play delivers a per-ABI split, so download size is smaller (not measured). |

> The AAB is signed with the production **upload key** (`CN=AL WADI, O=AL WADI, C=SA`, SHA-256 `6C:88:8D:C0:A8:53:73:6C:29:85:38:B1:5A:3F:02:66:7E:26:60:06:BF:79:2D:B5:48:0D:7C:27:CD:AD:EA:D1`); `jarsigner -verify` → `jar verified`. The APK size above is from the earlier verification-key build.

## Verified on the built APK

| Check | Tool | Result |
|---|---|---|
| targetSdk 36, compileSdk 36 | `aapt2 dump badging` | `targetSdkVersion:'36'` |
| Not debuggable | `aapt2 dump xmltree` | No `debuggable` attribute |
| No cleartext | Manifest and `network_security_config.xml` | Only `networkSecurityConfig`, no `usesCleartextTraffic`, no cleartext exceptions |
| ABIs | `aapt2`, AAB listing | `arm64-v8a`, `armeabi-v7a`, `x86_64` |
| 16 KB zip alignment | `zipalign -c -P 16 -v 4` | Verification successful |
| 16 KB ELF alignment (64-bit) | `llvm-readelf -l` | `libflutter.so` and `libapp.so` 0x10000; `libdartjni.so` and `libdatastore_shared_counter.so` 0x4000 (all at least 16 KB) |
| No debug libraries | APK listing | No Vulkan validation layers or kernel blob |
| Permissions | `aapt2` | INTERNET, fine and coarse location |

Android 16 (API 36): the build targets API 36 and passes the 16 KB checks. It has **not** been run on an Android 16 device yet.

## Production signing

The upload keystore was generated on 2026-12-01 at `%USERPROFILE%/.alwadi-signing/alwadi-upload.jks` (PKCS12, RSA 4096, alias `alwadi-upload`), outside the repo. The four variables are set for the Windows user. **Back up the keystore and `passwords.txt` from that folder to a password manager, then delete `passwords.txt`.** Enroll in Play App Signing on first upload.

`android/app/build.gradle` reads the signing values from environment variables and refuses to build a release without them. No credentials are stored in the repo.

```bash
export ANDROID_KEYSTORE_PATH=/secure/path/alwadi-release.jks
export ANDROID_KEYSTORE_PASSWORD=...
export ANDROID_KEY_ALIAS=...
export ANDROID_KEY_PASSWORD=...
flutter build appbundle --release   # Play upload
flutter build apk --release         # direct install
```

In CI, set the same four variables as secrets. Check the existing `.github/workflows/build_apk.yml` before relying on it.

## Build warnings (not errors)

- The Kotlin incremental cache printed a stack trace. This is a known issue on Windows when the project (D:) and Pub cache (C:) are on different drives, and the build still succeeded.
- `compileOptions` targets Java 1.8. AGP accepts this; raising it to 17 is optional and was not done.
