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
- `buildTtcOverview` in `engine/ttc.ts` counts fertile-window sex days from the legacy `log.sex` only, not `intimacyEvents`.
  `LogSheet.tsx` sets `sex` to the first legacy event selected, and that can be a drive level. Picking "high drive" and then
  "protected" stores `sex: 'high-drive'`, so the day is not counted. Found by reading the code, not by running it.

## Next: Milestone 2 (domain logic)
Write a script under `app/` that runs the TypeScript `engine/`, `lib/` (dates, assistantSafety, dateRange, assistantContext),
`db/taxonomy.ts` and `content/` over many inputs and saves JSON fixtures in `mobile/test/fixtures/`
(include `estimateAudit.test.ts` histories, leap days, DST, short/long cycles, missing logs, pregnancy and perimenopause);
then port the Dart code and tests to reproduce them.

## Milestone 2 — domain logic (in progress, done by the orchestrator, not a subagent)

Fixture pipeline:
- `app/scripts/fixtures/` holds the exporter. `scenarios.ts` copies the seeded generator from `estimateAudit.test.ts` (360 histories) and adds hand-made edge cases (leap days, DST, stale history, baseline clamp, luteal).
- Regenerate with `cd app && npx vitest run --config scripts/fixtures/vitest.config.ts`. That config only includes `*.export.ts`, so the app's `pnpm test` count stays 27 files / 210 tests.
- The JSON is written compact to `mobile/test/fixtures/<module>.json`, and each module gets a `test/domain/<module>_fixture_test.dart` that replays it.
- JS number semantics live in `lib/domain/js_math.dart`. Use `jsRound` for `Math.round` (halves round toward +∞) and `jsTrunc` for `Math.trunc`. Never use Dart's `round()` in domain code.

Status (stopped at a safe point on 2026-12-22; working tree clean, everything pushed):
- Done: engine/cycle.ts → lib/domain/engine/cycle.dart (380 fixture cases pass)
- Done: engine/cycleForecast.ts → lib/domain/engine/cycle_forecast.dart (378 scenarios × 5 option variants pass)
- Half done: none. Neither module's original unit tests (cycle.test.ts, cycleForecast.test.ts) are ported yet, so both stay `ported`, not `verified`.
- Not started: engine/stats, patterns, predictionContext, perimenopause, pregnancyDating, ttc, safety, reminders, reminderPreferences; lib/dateRange, lib/assistantContext, lib/assistant (safety parts); db/taxonomy; content/* (copy text word for word).

Decisions:
- Domain code is pure Dart under lib/domain (no Flutter imports). Result types have `toJson()` that mirrors the TS object shape, so fixtures compare directly.
- `test/domain/fixture_support.dart` provides `loadFixtureCases` and `expectJsonMatches`: deep JSON equality, a 1e-9 tolerance for numbers, and TS `undefined` keys treated as absent or null.
- Optional TS numbers stay `num?` where the TS clamps or truncates them (for example `baselineCycleLength`), so fractional inputs behave the same.
- Reminder Complete/Snooze is fixed in the port, not copied. The other known bugs are listed under `known_bugs_to_fix` in port_status.json, and each needs a test (see .prompts/3-port-to-flutter.md <known_bugs_to_fix>).
- Workflow (owner's instruction): the orchestrator ports milestones 2 and 3 itself. Sonnet subagents handle only setup and separate screens. Every agent diff is reviewed and tested before it's accepted. Stage files with explicit paths only, never `git add -A` or `git add .`. `.prompts/` is in .git/info/exclude. Commits are authored by the repo user, with no Claude co-author trailer.
- Pushing: if Git Credential Manager hangs, use `git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push`.

Design decisions for the rest of the port (planned, not built yet):
- `DailyLog` and `HealthProfile` will be Dart extension types over the raw JSON map, so unknown and legacy fields survive a load, save and export.
- `content/*`: generate the Dart from the TS with a script and check it with a fixture. Don't retype the text by hand.
- patterns, perimenopause, ttc and the reports need fixtures from a richer seeded log generator (symptoms, moods, tests, intimacy, temperatures) than the one in `scenarios.ts`.
- Sorting: JS `sort` is stable and Dart's `List.sort` is not. Use `mergeSort` from `package:collection`.
- `localeCompare`: Dart's `compareTo` gives the same order for ISO dates. For titles, signals and reminder ids (patterns.ts, reminders.ts) it can differ on case and punctuation, so cover those with fixtures.
- Number text: a Dart double prints as "28.0" where JS prints "28". Format numbers before putting them in user-visible or exported strings.
- Reminders need real IANA time zones (reminders.ts uses `Intl` with a `timeZone`), so Dart's local `DateTime` is not enough.
- ttc: port `buildTtcOverview` as it is until the owner decides on the sex-day bug listed under "Suspected bugs in the original".
- The TS sources for the remaining modules were skimmed for these notes. Re-read each one in full when porting it.

Exact next step:
1. Read app/src/engine/stats.ts and stats.test.ts in full.
2. Add app/scripts/fixtures/stats.export.ts over ALL_SCENARIOS, then run `cd app && npx vitest run --config scripts/fixtures/vitest.config.ts`.
3. Write lib/domain/engine/stats.dart and test/domain/stats_fixture_test.dart, and port stats.test.ts.
4. Run `bash mobile/tool/check.sh` and commit.
5. Then port cycle.test.ts and cycleForecast.test.ts, and mark those modules `verified`.
