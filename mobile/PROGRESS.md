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
Stage explicit paths only (never `git add -A`, `.`, `-u` or `commit -a`); `.prompts/` stays untracked; pushing the `flutter` branch is approved, pushing `main` is not.

## Suspected bugs in the original (for the owner to decide)
- `listenForReminderActions` in `native/notifications.ts` is never called, so Complete and Snooze do nothing.
  Not ported as a bug: the logic is ported with tests in milestone 6; stage 2 wires it to real notifications.
- `buildTtcOverview` in `engine/ttc.ts` counts sex days from the legacy `log.sex` only. **Decided: fixed in Flutter**, see
  "Sex-day fix" below.
- `lib/assistantContext.ts` also reads the legacy `log.sex` when the user shares the fertility category, so a drive level can
  be sent as if it were sex, and later selections are left out. Ported as it is, because fixing it would change what is sent
  to an AI provider. Owner to decide.
- `collectExport` in `db/transfer.ts` leaves out `contraceptionRegimens`, so contraception history is lost when moving to a
  new phone by export or backup. Found by reading the code. Owner to decide.

## Milestone 2: Domain logic (done)

Fixture pipeline:
- `app/scripts/fixtures/` holds the exporter. `scenarios.ts` copies the seeded generator from `estimateAudit.test.ts` (360 histories) and adds hand-made edge cases (leap days, DST, stale history, baseline clamp, luteal).
- Regenerate with `cd app && npx vitest run --config scripts/fixtures/vitest.config.ts`. That config only includes `*.export.ts`, so the app's `pnpm test` count stays 27 files / 210 tests.
- The JSON is written compact to `mobile/test/fixtures/<module>.json`, and each module gets a `test/domain/<module>_fixture_test.dart` that replays it.
- JS number semantics live in `lib/domain/js_math.dart`. Use `jsRound` for `Math.round` (halves round toward +∞) and `jsTrunc` for `Math.trunc`. Never use Dart's `round()` in domain code.

Result (2026-12-22): every module in `engine/`, `content/`, `db/taxonomy.ts` and the pure parts of `lib/` is ported. The
original unit tests are ported too. `flutter test test/domain` passes with 4619 tests, `flutter analyze` is clean, and the
original suite still passes (27 files, 210 tests).

- `logs.json` holds 468 histories (378 base, 90 with dense symptom, mood, test and intimacy logs). `stats`, `patterns`,
  `perimenopause`, `ttc`, `predictionContext`, `schema` and `assistantContext` refer to them by index.
- `lib/domain/taxonomy.dart` and `lib/domain/content/*` are generated by `app/scripts/fixtures/content.export.ts`. Do not edit
  their text by hand. Run `dart format mobile/lib/domain` after generating.
- `lib/dates.ts` has no fixture. It formats dates for display with the device locale, so it has unit tests only.

### Sex-day fix (owner decision, 2026-12-22)
The old app reads sex days from the legacy `sex` field, which can hold a drive level. The Flutter app differs on purpose;
`app/` is unchanged.
- `intimacyEventsOf` in `daily_log.dart` is the one shared helper. It uses `intimacyEvents`, and falls back to `sex` only when
  `intimacyEvents` is missing. An empty list means nothing was logged.
- ttc counts a day once if it includes `protected` or `unprotected`. Drive levels and other types do not count.
- perimenopause uses the same helper to decide whether a day has an entry.
- `assistantContext` keeps the old behaviour for now (see the suspected bugs list).
- `ttc.json` and `perimenopause.json` still hold the original results. `intimacyDifferences.json` lists each case that must
  differ, with both values, and the replay test fails if the original value in it goes stale.

### Known difference from the fixtures' environment
- `Africa/Casablanca` is not in the reminder fixtures. Morocco moved to UTC+0 on 2026-09-20. The Node used here has tzdata
  2026a (old rule) and Dart's `timezone` 0.11.2 has 2026e (new rule). A unit test in `rules_test.dart` checks the new rule.
- Time zone rules are bundled in the app, so the `timezone` package needs updating when rules change.

Decisions:
- Domain code is pure Dart under lib/domain (no Flutter imports). Result types have `toJson()` that mirrors the TS object shape, so fixtures compare directly.
- `test/domain/fixture_support.dart` provides `loadFixtureCases` and `expectJsonMatches`: deep JSON equality, a 1e-9 tolerance for numbers, and TS `undefined` keys treated as absent or null.
- Optional TS numbers stay `num?` where the TS clamps or truncates them (for example `baselineCycleLength`), so fractional inputs behave the same.
- Reminder Complete/Snooze is fixed in the port, not copied (`applyReminderAction` in `reminder_preferences.dart`). The other known bugs are listed under `known_bugs_to_fix` in port_status.json, and each needs a test (see .prompts/3-port-to-flutter.md <known_bugs_to_fix>).
- Workflow (owner's instruction): the orchestrator ports milestones 2 and 3 itself. Sonnet subagents handle only setup and separate screens. Every agent diff is reviewed and tested before it's accepted. Stage files with explicit paths only, never `git add -A` or `git add .`. `.prompts/` is in .git/info/exclude. Commits are authored by the repo user, with no Claude co-author trailer.
- Pushing: if Git Credential Manager hangs, use `git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push`.

Decisions made while porting:
- `DailyLog` and `HealthProfile` are Dart extension types over the raw JSON map, so unknown and legacy fields survive a load, save and export.
- `content/*`: generate the Dart from the TS with a script and check it with a fixture. Don't retype the text by hand.
- Sorting: JS `sort` is stable and Dart's `List.sort` is not. Use `mergeSort` from `package:collection`.
- `localeCompare`: Dart's `compareTo` gives the same order for ISO dates. For titles, signals and reminder ids (patterns.ts, reminders.ts) it can differ on case and punctuation, so cover those with fixtures.
- Number text: a Dart double prints as "28.0" where JS prints "28". Format numbers before putting them in user-visible or exported strings.
- Reminders need real IANA time zones (reminders.ts uses `Intl` with a `timeZone`), so Dart's local `DateTime` is not enough.

- New packages: `collection` (stable `mergeSort`), `intl` (date text), `timezone` (IANA zones for reminders).

## Next: Milestone 3 (encryption and storage)
`crypto/vault.ts`, `db/encryption.ts`, `db/schema.ts` (storage), `db/transfer.ts`, `lib/backup.ts`, `lib/partnerSharing.ts`
(delete only), `native/secureVault.ts` and `native/healthImport.ts`.
