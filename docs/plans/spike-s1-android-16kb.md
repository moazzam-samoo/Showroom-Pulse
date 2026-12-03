# Spike S1: Isar on Android and the 16 KB page-size rule

Date: 2026-12-04. Branch: `spike/android-16kb`. Plan reference: [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md), task A3, decision D6.

## Question

Google Play requires every 64-bit native library in a new app or update to support 16 KB memory pages. Each `.so` must have its ELF `LOAD` segments aligned to at least `0x4000`, and the APK must store the libraries 16 KB-aligned. The question was whether the app's local database (Isar 3) meets this rule, and if not, what the fix costs.

## Result: go, with the `isar_community` fork

| Check | Isar `3.1.0+1` (`isar_flutter_libs`) | `isar_community` `3.4.1` |
|---|---|---|
| `libisar.so` LOAD alignment, arm64-v8a | `0x1000`, **fails** | `0x4000`, passes |
| `libisar.so` LOAD alignment, x86_64 | `0x1000`, **fails** | `0x4000`, passes |
| armeabi-v7a, x86 (not required) | `0x1000` | `0x4000` |
| Release APK `zipalign -c -P 16 -v 4` (build-tools 36.1) | not built | Verification successful |
| All `.so` in the APK (`libapp`, `libflutter`, `libdartjni`, `libisar`) | n/a | `0x4000` or `0x10000` |
| Last release | 2023, unmaintained | 2026-10-13, maintained (github `isar-community/isar-community`) |

Isar 3.1 cannot ship on Google Play. The community fork can.

## What was done

1. Measured `libisar.so` from both packages with `llvm-readelf -lW` (NDK 28.2).
2. Built a throwaway Flutter app with `isar_community` 3.4.1 and one `@collection`, ran `flutter build apk --release`, and checked it with `zipalign -c -P 16 -v 4` and `llvm-readelf` on every bundled `.so`.
3. Switched this app to the fork on the spike branch:
   - `pubspec.yaml`: `isar` → `isar_community`, `isar_flutter_libs` → `isar_community_flutter_libs`, `isar_generator` → `isar_community_generator` (all `^3.4.1`).
   - 60 files: `package:isar/` → `package:isar_community/` (mechanical).
   - `test/helpers/test_env.dart`: loads `libisar.dll` from `isar_community_flutter_libs`.
   - `build_runner` regenerated 13 `*.g.dart` files. Only the schema `version` string and one lint ignore changed. **Schema ids are unchanged.**
4. `flutter analyze`: no errors or warnings. `flutter test`: all 357 tests pass.
5. **File compatibility:** a database written by Isar 3.1.0+1 (fixture `test/fixtures/isar_3_1_0.isar.gz`, generated with the old engine) opens with the fork. Every collection, an `IsarLink`, embedded objects (tax rules), dates and unique indexes are intact, and new writes work (`test/core/isar_file_compat_test.dart`). Existing shops can upgrade without a data migration. Checkpoints (raw `.isar` copies) are covered by the same check.
6. `flutter build windows --release` works. The fork's DLL is `libisar.dll` (it was `isar.dll`). The installer copies `Release\*.dll`, so it needs no change. Run `flutter clean` before a release build so the old `isar.dll` and `isar_flutter_libs_plugin.dll` from earlier builds are not shipped.

## Not done in this spike

- No run on an Android 15+ device or a 16 KB emulator (none was attached). The static checks above are the ones Play Console applies. Run the APK on a 16 KB emulator image during R0 anyway.
- The full app was not built for Android. It is Windows-only today (`Platform.isWindows`, `window_manager`, tray, PowerShell device id). The mobile app in R3 is a separate client, so this is expected.

## Decision proposed for D6

Use `isar_community` on Windows now and on Android later. Move the `main` branch to it in task R0.9 (or earlier, as a small standalone change: the diff on this branch is mechanical and fully tested). Watch the fork's release activity. If it stops being maintained, the domain package (S2) keeps the database behind repositories, so a later move to another store stays contained.
