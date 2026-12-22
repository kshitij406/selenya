# Selenya Flutter port: progress

Spec: `.prompts/3-port-to-flutter.md` (untracked, local only). Reference behaviour: `app/src`.
Tracking: `port_status.json` (every source file, test file and feature; `stage2` lists native integrations).

## Milestone 1: Setup (done)

### Toolchain (checked 2026-12-22)
- Flutter 3.50.0 stable (Dart 3.14.0), revision ab2912035e from 2026-11-09. Not upgraded.
- Android SDK 36.0.0 at `%LOCALAPPDATA%\Android\Sdk`, platform android-37, build-tools 36.0.0, emulator 35.4.9.
  Android licences were not all accepted; accepted with `flutter doctor --android-licenses` (required to build).
- Gradle JDK: Android Studio JBR, OpenJDK 21.0.5. The `java` on PATH is 1.8.0_441 (not used by Flutter).
- Node v22.23.2, pnpm 10.33.0.
- Emulators (AVDs existed already, none created): `Medium_Phone_API_36`, `Pixel_5`. No device attached at start. `Medium_Phone_API_36` was booted successfully (sys.boot_completed=1) and then shut down; the app was not installed or run on it in this milestone.
- Windows desktop, Chrome and Edge are also available; Visual Studio Build Tools 2019 only. Not used (targets are Android and iOS).
- iOS cannot be built or tested on this Windows machine.

### Baseline: existing TypeScript suite
`pnpm install --frozen-lockfile && pnpm test` at repo root: **27 files, 210 tests, all passing** (matches the expected baseline).

### Scaffold decisions
- `flutter create --org app.lunara --project-name selenya --platforms android,ios mobile`.
- Android `applicationId` and `namespace` = `app.lunara.mobile`; `MainActivity` is Kotlin at
  `android/app/src/main/kotlin/app/lunara/mobile/MainActivity.kt`; minSdk 24; targetSdk 36; label "Selenya".
- iOS bundle id `app.lunara.mobile` (RunnerTests: `app.lunara.mobile.RunnerTests`); display name "Selenya".
- The scaffold's release build type signs with the debug key. This is a placeholder: release signing
  (`key.properties` / keystore) is deliberately not touched here and needs the owner before any Play upload.
- No dependencies added beyond scaffolding. Stack packages (Riverpod, go_router, Drift, crypto) are added when first needed.
- `LunaraCycleWidgetProvider` and the Keystore vault are stage-2/milestone-3 work; nothing in the scaffold touches them.

### Layering (`mobile/lib`, folders created as code arrives)
- `domain/`: pure Dart, no Flutter imports (engine, dates, safety, taxonomy, content).
- `data/`: Drift database, encrypted storage, import/export, crypto.
- `services/`: native services behind interfaces (vault, biometrics, health, notifications, widgets, PDF);
  debug-only fakes; release builds must report unavailable.
- `ui/`: theme, shared components, screens, Riverpod providers, go_router routes.

### How to run checks
- Bash: `mobile/tool/check.sh`
- PowerShell: `mobile/tool/check.ps1`
Both run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`.
Original suite: `pnpm test` at the repo root.

### Git rules in force
Stage explicit paths only (never `git add -A`, `.`, `-u` or `commit -a`); `.prompts/` stays untracked; no push until the owner has reviewed.

## Suspected bugs in the original (for the owner to decide)
- `listenForReminderActions` in `native/notifications.ts` is never called, so Complete and Snooze do nothing.
  Not ported as a bug: the logic is ported with tests in milestone 6; stage 2 wires it to real notifications.

## Next: Milestone 2 (domain logic)
Write a script under `app/` that runs the TypeScript `engine/`, `lib/` (dates, assistantSafety, dateRange, assistantContext),
`db/taxonomy.ts` and `content/` over many inputs and saves JSON fixtures in `mobile/test/fixtures/`
(include `estimateAudit.test.ts` histories, leap days, DST, short/long cycles, missing logs, pregnancy and perimenopause);
then port the Dart code and tests to reproduce them.
