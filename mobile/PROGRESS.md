# Selenya Flutter port: progress

Spec: `.prompts/3-port-to-flutter.md` (untracked, local only). Reference behaviour: `app/src`.
Tracking: `port_status.json` (every source file, test file and feature; `stage2` lists native integrations).

## Where the port stands (2026-12-22)

Stage 1 and stage 2 milestones 1 to 3 are done. Work continues on the Android release (milestones 4 to 6).

**Works on Android:** everything from the original except what is listed next, including moving the original's data, biometrics, the
widget, reminders and PDF reports. **On iPhone** an unsigned app builds, with Face ID and the icon choice. Nobody has run it on a phone.

**Left out on purpose:** partner sharing, creating cloud backups, OpenRouter sign-in links.

**Postponed until after the Android release (owner decision, 2026-12-22):** Apple Health and the iPhone widget. The sideloaded iPhone app
could not use them anyway. Settings shows both as "Unavailable" and tapping them is harmless; `native_services_test.dart` checks it.

**Needs the owner:** removing `app/`, merging into `main`, and opening the signing files. Ask before each.

**Could not be tested:** a physical phone, TalkBack or VoiceOver, and a real answer from an AI provider (needs a key).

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
  Not ported as a bug: the logic is ported with tests (`updateReminderOccurrence`); stage 2 wires it to real notifications.
- `buildTtcOverview` in `engine/ttc.ts` counts sex days from the legacy `log.sex` only. **Decided: fixed in Flutter**, see
  "Sex-day fix" below.
- `lib/assistantContext.ts` also reads the legacy `log.sex` when the user shares the fertility category, so a drive level can
  be sent as if it were sex, and later selections are left out. **Fixed in Flutter** (owner decision): only protected and
  unprotected sex are sent. The fixture test corrects the original's answers for this.
- Cloud restore can never succeed in the original. `enableBackup` encrypts with the recovery code as shown, dashes included, but
  `restore` removes the dashes before decrypting, so the key differs. Shown by running the original code: it answers "Could
  not decrypt" for its own backup (`backup.oldRestoreError` in `transfer.json`). Fixed in Flutter, which tries both forms.
  Partner viewing has the same fault.
- `collectExport` in `db/transfer.ts` leaves out `contraceptionRegimens`, so contraception history is lost when moving to a
  new phone by export or backup. **Fixed in Flutter.**
- Today shows only a comma where the estimate would be when estimates are paused. **Fixed in Flutter:** a dash.
- The onboarding summary checks period dates in pregnancy mode, so it can say a date is missing after one was given. The bleeding
  pattern question is asked but the answer is never saved. The summary button says "Continue to optional AI" to under-18s, who
  are not offered that step. **All fixed in Flutter.** The bleeding question is gone.
- Onboarding mentions asking Android for health access, which the Android app does not have. **Fixed in Flutter:** shown only
  where health import exists.
- Onboarding suggests a `claude setup-token` subscription token as the credential for this app. **Removed in Flutter:**
  Anthropic's terms do not let other apps use subscription logins. Such a token is never saved or sent.
- Number fields accept values outside a sensible range, for example a BBT of 99. **Fixed in Flutter** for new values
  (`domain/limits.dart`). A saved value outside the range stays until the user changes it.
- With a PIN set, the original locks again whenever a PIN or profile setting changes. Not ported: the Flutter app locks on
  start and when it leaves the screen.
- Pregnancy checklist: ticks are saved but never shown again, and the first tick on a new visit replaces the saved list.
  Seen in the running old app. **Fixed in Flutter.**
- Pregnancy guide: from week 43 it opens on week 42 and still offers "Return to your current week". Checklist ticks can also be
  changed while viewing a partner's data (**the ticks are fixed in Flutter**, the week is not).
- Trends shows "Positive OPK logs" only with three or more temperatures, so someone who logs only ovulation tests never sees it. The
  count also covers more days than the chart above it. Ported as it is.
- Doctor report: "Current contraception context" reads only the profile, so it can say "unknown" while the cycle report lists a
  method with dates. The text below also says no start date was recorded, even when there is one. **Fixed in Flutter.**
- Reports say "1 days", "1 entries" and "1 completed cycles". Ported as it is.
- Trying to conceive: the pregnancy-test message shows a raw date such as "2026-08-06". The page calls the window a "six-day
  calendar estimate" but its strip shows seven days. Ported as it is.
- Perimenopause: "Your recent symptoms" counts only six symptom names, while the domain scores use a longer list and events, so a
  score can come from something the list never shows. Symptom rows show an arrow but do nothing when tapped. Ported as it is.
- Contraception and tracker order can be changed while viewing a partner's data. Deleting a contraception entry does not ask first,
  and a renewal interval of 0 is saved without a renewal date. **All fixed in Flutter.**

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

## Milestone 3: Encryption and storage (done)

- `lib/data/crypto.dart`: export envelope, blob ids and PIN hash. Same format and iteration counts as `crypto/vault.ts`.
- `lib/data/database.dart` and `health_store.dart`: one Drift table of sealed records. Each record is AES-256-GCM with a fresh
  IV under the vault key `db-encryption-key`. The record kind and primary key stay readable, as in the original. The row's
  kind and id are authenticated too, so rows cannot be swapped.
- `lib/data/transfer.dart`: export and import. `lib/data/relay.dart`: cloud restore and "delete all data".
- `lib/services/secure_vault.dart`, `SecureVault.kt`, `SecureVault` in `AppDelegate.swift`: same alias, preferences file,
  Keychain service and stored format as the original.

Packages: `webcrypto` (BoringSSL, from the google/webcrypto.dart repository; runs PBKDF2 natively in its own isolate). `cryptography` was the other
candidate, but its last release was in November 2025 and it was forked over lack of maintenance. `drift` with `path_provider`,
`path`, `uuid`, `http`. `drift` bundles SQLite itself, so no `sqlite3_flutter_libs`. After changing `database.dart`, run
`dart run build_runner build`.

### Proof that exports open in both directions
`bash mobile/tool/check_exports.sh` runs the whole loop with 80 days of data, an odd passphrase and one day with every field:
1. The unmodified TypeScript app writes plain and passphrase-protected exports, with leaked secrets in them.
2. Dart opens both, compares every record, then writes its own plain and protected files.
3. The TypeScript app opens those and compares every record.

Step 3 was also run once in real Chromium against the old app's own dev server: all four files (two from each app) opened
10 times out of 10, and the stored records matched. That script is not in the repo because it needs Playwright.
Under Node, `fake-indexeddb` sometimes closes the transaction that `applyImport` encrypts in, so the check bypasses that
wrapper. Chromium does not have the problem.

### Differences from the original, on purpose
- Exports leave out, and imports ignore, every name in `deviceOnlySettings`: PIN hash and salt, PIN lockout state, legacy AI key,
  recovery code, partner codes, partner state and the relay address. The relay address is included because an import that
  changed it would send "delete all data" to the wrong server.
- Import is all or nothing. A wrong type in a field the original never checks drops that field, not the day.
- If the vault has no key but encrypted records exist, the app stops with `DatabaseKeyMissing`. The original would create a new
  key, which makes the old records unreadable for good.
- "Delete all data" deletes the user's cloud backup and partner copy first and returns the ones that failed. It never uses
  `partnerViewCode`, because that copy belongs to someone else.

### Checked on the Android emulator (API 36)
`flutter test integration_test/storage_test.dart -d emulator-5554`: vault, database file and key derivation pass. Two
600,000-round derivations took 542 ms. The iOS vault is written but has never been compiled.

`tool/check_old_vault.sh emulator-5554 <original debug APK>`: the original app was installed and opened, this app was installed
over it, and it opened the database key the original had saved. Emulator only, because the script uninstalls the app.

### For stage 2
- The original app is version code 2. The Flutter app's version code must be higher, or it cannot be installed as an update.
- Data in the original's WebView database is not read yet.

## Milestone 4: Design system (done)

- `lib/ui/theme.dart`: colours, shadows, radii, motion, text styles, input and dialog themes. `lib/ui/components/`: page and overlay
  frames, card, buttons, chips, fields, setting rows, sheet, tab bar, date strip, safety banner, brand mark, startup error.
- Newsreader and Figtree are bundled from the Google Fonts repository with their OFL licences, which also appear on the licence
  page. The original names these fonts but never loads them, so it shows the system serif and sans instead.
- Rules used by one screen only stay with that screen. `app.css` holds several overridden versions of the same rules, so
  sizes are taken from the running app.
- Added `path_parsing` (Flutter team) to draw the original's icons from their own SVG path data.
- The date strip scrolls with a `PageView`; sheets, dialogs and page transitions are Flutter's own.

`test/ui/components_test.dart` checks layout at normal and double text size, spoken labels, the week swipe, the tabs and the sheet.
Screens are compared with the original at 412x915 with the clock set to 2026-07-15.

## Milestone 5: Main screens (done)

- `lib/app/`: providers, router, app frame with the lock. `lib/ui/screens/`: onboarding, Today, log sheet, calendar, PIN lock, settings
  with reminder settings. Decisions without widgets are in `*_model.dart`, `settings_actions.dart` and `domain/log_draft.dart`.
- `lib/services/native_services.dart` has the interfaces for biometrics, Apple Health, notifications and widgets. The app uses the
  `Unavailable...` versions until stage 2, and the screens say so. Reminder choices are saved, with a note that they cannot be
  delivered yet.
- Added `share_plus` (save an export through the share sheet), `file_selector` (Flutter team, pick a file to import) and
  `url_launcher` (Flutter team, open links). The time zone name comes from a small channel in `MainActivity` and
  `AppDelegate`, so no package is needed for it.
- Dates follow the reader's kind of English. The app's text is English only, as before.

### Differences from the original, on purpose
- Creating a cloud backup and partner sharing are gone. Restoring, file export and file import stay. A phone that was viewing a
  partner's data stays read-only.
- "Delete all data" says which copies on the backup server could not be deleted.
- The privacy policy is linked from onboarding and Settings. Settings also names Lunara and lists the open-source licences.
- Android shows no health import. The Apple Health rows appear on iOS only.
- The PIN and passphrase questions are the app's own dialogs with hidden input, instead of browser prompts.

### Checked
- `test/app/`: setup, logging, calendar, PIN lock with its waiting time, export and import, delete all data, partner view, and
  double text size.
- `integration_test/app_test.dart` on the API 36 emulator with the real Keystore and database: setup, log a period, see an estimate,
  open the app again, data still there. It erases the app's data, so it refuses to run without `ERASE_DEVICE_DATA`.
- Screenshots next to the original at the same size and date: Today (empty, normal, heavy), all steps of the cycle route in onboarding,
  log sheet, calendar, year view, settings, PIN lock, and large text. `tool/preview.sh` makes them.
- Not checked: anything on iOS, a real TalkBack session, and Today in pregnancy, TTC and perimenopause mode against the original
  (planned for milestone 7).
- Tests that use `TestApp` must read the store through `tester.runAsync`, and never from inside a failing `expect` there.

## Milestone 6: Other screens (done)

One file per screen in `lib/ui/screens/`, one test file per screen in `test/app/`.

### AI assistant
- `lib/data/assistant_client.dart` calls the providers directly, `lib/ui/screens/assistant.dart` is the screen.
- Keys are only in the vault. A test checks that they are in neither the settings nor an export.
- Differs on purpose: the `aiBaseUrl` setting is not used. No screen could set it, but an imported file could, and the
  key and shared health data would then go to that address. There is also no build-time default key.
- A saved model that is no longer offered falls back to the default, both on screen and in the request. The original showed the
  default but still asked for the old model.
- Not checked: a real answer from a provider, because that needs someone's key.

### Pregnancy guide
- The date comes from `storedPregnancyDating`. Without a usable date it shows the original's "Check the pregnancy date" page.
- "This week" was compared with the original. Checklist and Questions were checked against the source only.

### Insights and articles
- Compared with the original: empty, normal and heavy data, and an article.
- An unknown article address shows an empty page with a back button.
- Found on the way and fixed: pages with tabs could end behind the tab bar (`AppPage`).

### Trends (Graphs)
- Compared with the original: empty, normal and heavy data. Drawings are in `graphs_painters.dart`.
- The 6 or 12 cycle choice and the article search text stay when you change tabs, because Flutter keeps the tabs. The original
  forgot them. The bars do not grow in when the page opens.

### Cycle report and doctor report
- Compared with the original: empty, normal and heavy data. Print and share go through `reportsProvider`. Until stage 2 the
  buttons are disabled and the pages say so. Print (Android and iOS) and share (iOS) are wired and only need a real `ReportService`.
- Custom dates use the system date picker. A long value on the doctor report drops below its label.
- Dates without an explicit locale now follow the reader's kind of English (`Intl.defaultLocale`, set in `app.dart`).

### Trying to conceive and perimenopause
- Compared with the original on heavy data. Empty data was checked by tests only.
- "Start a check-in" closes the page and opens today's log, as in the original. In a partner view it opens read-only.
- The cycle report, pregnancy, trying to conceive and perimenopause pages now share `lib/ui/components/health.dart`.
- At large text sizes the headings, their captions and the symptom bars stack, and the page's large title stops growing at 1.35
  times. Without this, words were cut in the middle at double size.

### Contraception and tracker order
- Compared with the original on normal data. The state with saved entries was checked by tests and against the source only.
- The renewal interval takes up to four digits. The original also took negatives, decimals and numbers too large for a date.
- The start date uses the same row and system date picker as the other screens.

## Milestone 7: Final check (done)

- Release build on the API 36 emulator, from a fresh install: onboarding, import of a 345-day file through the system picker (about 4
  seconds), a new period log, force-stop and reopen. All data was still there. About 4 seconds to start and 4 more to show Today.
- In the same build: calendar, tabs, tracker order, cycle report, contraception, AI settings, doctor report, and the share sheet for an export.
- `integration_test/app_test.dart` and `storage_test.dart` pass on the emulator. The original suite still passes: 27 files, 210 tests.
- New `test/app/today_modes_test.dart`: Today in the other three modes, and the support prompt appearing once.
- The PIN tests sometimes failed on a busy machine because their helper waited for a text the page never shows. Fixed in the test.
- The release build is signed with the debug key, as set up in milestone 1. No keystore was touched.

# Stage 2: integrate and release

Spec: `.prompts/4-integrate-and-release.md` (untracked, local only), plus the owner's additions of 2026-12-22: carry over checklist ticks
and contraception history, fix those two bugs right after milestone 1, (later replaced by the new logo, below) replace the icon and launch screen in milestone 5, leave the other
known bugs, skip visual polish.

## Milestone 1: Moving the original app's data (Android)

- `LegacyWebData.kt` opens a hidden WebView on `https://localhost/selenya-legacy-reader.html`, which it serves itself from
  `assets/legacy_reader.html`. Every other request gets a 404, so nothing reaches the network. The page reads the IndexedDB database
  `lunara` in one read-only transaction and hands the rows over still encrypted. The address is Capacitor's default (`CapConfig.java`), and
  the original never set another one.
- `lib/data/legacy_migration.dart` decrypts with the existing key, replaces the new database's content in one transaction, reads
  everything back and compares it, and only then marks the move as done (`Milestones` table). Until then the app opens nothing else, so a
  killed run simply starts again.
- All six tables are moved. `cycles` was never encrypted or written to by the original, but is kept anyway. Versions 1 and 2 of
  the old database and rows from before encryption work too.
- The secrets (database key, AI keys) stay where they are: both apps use the same vault.
- The old database is only read and is never deleted in this release. After "Delete all data" it stays on the phone as ciphertext whose
  key is gone. Rows from before encryption would stay readable, but every version on Play encrypted them.
- "Delete all data" keeps the mark, or the next start would bring the deleted data back.
- If database files exist but hold no database, the app reports a failure instead of starting empty.
- iOS is not migrated: the original was never released there.

Tests: `test/data/legacy_migration_test.dart` replays `test/fixtures/legacyDatabase.json`, which the original app wrote on an
emulator. `tool/legacy/run.sh` does the whole update on an emulator, `tool/legacy/failures.sh` the failure cases.

Checked on the API 36 emulator (22 December 2026), updating the original app in place: varied, empty, version 1 and version 2
data; 5000 days killed 10 times (release) and again 5 times (debug) and 6 times (release) on the final code. Every record and
secret matched each time. A missing key and a damaged database are reported, change nothing, make no new key, and the move
finishes once they are repaired. A PIN set in the original app opens the updated one.

### New logo

- Files come from the owner's logo folder, unchanged. Sources for the README and the store are in `docs/logo`.
- Android has one launcher entry per icon (`activity-alias`), switched by `AppIcon.kt`. The system remembers the choice, so it is
  in no setting, export or backup. `MainActivity` stays enabled, so notifications and widgets must open that, never an alias.
- Checked with the Pixel launcher only: a home screen shortcut of the original app survives the update, and survives every
  switch. Switching can close the app's screen, which the dialog says first. Other launchers are not tested.
- The iPhone side has never been compiled or run yet. That is milestone 3.
- `res/raw/keep.xml` keeps `ic_notification` in release builds.
- The debug manifest has an extra launcher filter that no launcher matches, because `flutter run` ignores aliases.
- Old artwork left: the launcher and splash images inside `app/` (deleted with it in milestone 4) and
  `docs/store-screenshots` (retake after the redesign).

### Milestone 2: native services (in progress)

Android, each checked on the API 36 emulator:

- **Biometrics** (`Biometrics.kt`): right finger opens, wrong finger does not, cancel falls back to the PIN without an error.
  On Android 9 the phone cannot say beforehand whether a finger is set up. Not tested there.
- **Widget** (`LunaraCycleWidgetProvider.kt`): a widget placed by the original app survives the update, keeps its text and
  opens the app. "Delete all data" now empties it.
- **Reminders** (`notifications.dart`, `app/reminders.dart`): planned again on every start, because the original's do not
  survive the update, only 30 days are planned ahead, and the time zone may have changed. Done and Snooze open the app, as in
  the original. Both checked with the app killed and locked, and Done with another app icon active. Reminders survive a restart.
  They can come a minute or more late: the exact alarm permission the original had is removed (owner decision, 22 December 2026).
- A reminder already on screen when the app icon is changed may not open the app when tapped. Not tested.

- **Reports** (`report_document.dart`, `report_pdf.dart`): laid out as pages of selectable text with the `pdf` package and printed or
  shared through `printing`, which has the native code for both systems. The doctor report's screen and PDF use the same list of
  rows. Unlike the original's print, the cycle report keeps the contraception context and the closing note. Both reports were
  opened in Android's print dialog, and one saved as a PDF and read back. Dates in the cycle report have no year, as on screen.

**Cloud backup restore** (`tool/cloud_backup/run.sh`): the original app runs in Chrome and backs up through its own Settings button to
the real Worker, run locally. Dart restores it over HTTP and every record matches. An unknown code, a missing backup and an unreachable
server change nothing. "Delete all data" removes the copy on the server. A backup that arrives but cannot be decrypted is covered by
`transfer_test.dart`, because with the real Worker a wrong code always asks for a different, missing backup.


### Milestone 3: iPhone build (done)

- Done when the unsigned app with Face ID and the icon choice was built: run 51151007893, commit ab85cb4, 22 December 2026.
- `.github/workflows/ios.yml`: a push that changes the app builds the IPA and keeps it for 14 days. Flutter, pub and Swift packages are
  cached. The simulator tests run only when started by hand: `gh workflow run ios.yml --ref flutter`.
- **The simulator tests have never run.** GitHub had no Mac free and dropped the job each time, so Face ID, printing and reminders are
  compiled but not tried. GitHub's Macs are often busy: group iPhone changes into one push, and do not wait for them.
- Left for after the Android release: Apple Health, the widget, and hiding the page in the iPhone app switcher when a PIN is set.

### Milestone 4: checks, documents and clean-up (in progress)

- `.github/workflows/checks.yml` runs the format check, analysis and all tests on Linux, in three parallel jobs. Passed on 3c2ef1b.
- README, privacy policy, changelog, architecture, store texts and Play data answers now describe the Flutter app.
- The app says once what changed, on Today after the first start with moved data (`update_notice.dart`).
- Still to do: removing `app/` (ask first).

### Milestone 5: signing (prepared)

- `android/app/build.gradle.kts` reads `android/key.properties`. Without it a release APK gets the debug key and a bundle is refused.
  Tried with a throwaway key, which is deleted.
- The owner's signing files have not been opened or copied. Ask first. Compare the certificate with the one on Play before uploading.

### Milestone 6: review of migration, encryption and permissions (fixes done)

A fresh review found no way for a normal update to lose data. Fixed, with tests unless noted:

- A mistyped backup address made "Delete all data" fail every time.
- Backup addresses with plain http were accepted. Only https is now, and redirects are not followed.
- Exported and picked files stayed readable in the temporary folder. It is emptied at every start and after "Delete all data". Phones
  only, because on a computer the folder belongs to every program. Checked on the emulator.
- Changes that failed to save said nothing, and the system log could get the date. `trySave` says so, and `main.dart` logs only the
  type of an error. No unit test.
- A second start of the app during the move could have replaced newer entries.
- Something saved while everything was being deleted could have stopped the app from opening again.
- A copy shared with a partner could no longer be deleted on its own. Settings has a button for it.
- A move cut short on a phone without an old database could have been reported as damage. Checked on the emulator with three kills.
- Android could copy the encrypted database to a new phone without its key. Excluded in `data_extraction_rules.xml`. Not tested.
- The app switcher showed the last page despite a PIN. Android 13 and later: always blank once the app is left. Older Android: blank while a PIN is on, which also
  blocks screenshots. Both checked on emulators (API 36 and 31). iPhone: covered while a PIN is on, compiled only, never run.

Run again afterwards on the API 36 emulator: `tool/legacy/run.sh` with varied data and three kills (release build), `failures.sh`, and
`tool/cloud_backup/run.sh`. All passed.

**Unreadable old records** (owner decision): from the second failure on, the app offers to open without them, but only when the key opens
more than half of the encrypted records. It names how many, of what kind and their dates. A wrong or missing key still stops everything.
Nothing is left out that the user did not agree to. The list is kept encrypted on the phone, and "Records left behind" in Settings tries
again: what was saved since then wins. Tests: one record, several, a wrong key, a missing key, half a PIN. `tool/legacy/unreadable.sh`
does it on an emulator with two damaged days and a damaged PIN, and every record was back at the end.
