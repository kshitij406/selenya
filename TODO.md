# TODO

Known gaps, each checked against the code on 2026-12-22. Order is rough priority.

## Before the next Play submission

- [ ] `PRIVACY_POLICY.md`, `docs/PLAY_CONSOLE_SUBMISSION_DATA.md` and
      `docs/STORE_LISTING_COPY.md` still advertise Android Health Connect.
      Android has none since `f8bb1a4`. Remove those claims, and the Health
      Connect rows in the Data Safety answers, before submitting.
- [ ] Android Health Connect Java code is still in
      `app/android/app/src/main/java/app/lunara/mobile/LunaraNativePlugin.java`
      and `HealthValueNormalizer.java`. It is unreachable. Re-enabling it
      needs a verified Organization developer account.

## Data and privacy

- [ ] Core data is Dexie (IndexedDB) with AES-256-GCM per record. A native
      encrypted SQLite store (SQLCipher) is not built. Needs versioned
      migration, rollback and interrupted-upgrade tests.
- [ ] Partner sharing has no background sync. Push and pull are manual
      buttons in Settings and on Today.
- [ ] Age gate is a fixed minimum of 13 (`Onboarding.tsx`). No region-aware
      age or consent policy.

## Features

- [ ] Reminder action taps are not persisted. `listenForReminderActions` in
      `app/src/native/notifications.ts` is never called, so Complete and
      Snooze from a notification do nothing in app state.
- [ ] Android has no native PDF export, only the system print dialog
      (`app/src/native/reportExport.ts`).
- [ ] Onboarding has no permission-denied, retry or revoke states, and one
      primary mode only (no multi-goal or mode-transition history).
- [ ] Missing flows: postpartum, pregnancy loss, appointments and tests,
      deeper TTC protocol, perimenopause surgery and hormone-therapy context.
- [ ] No audit history for edits to logged values.

## Validation

- [ ] Clinical and editorial review of safety rules, forecasts and bundled
      content (`docs/HEALTH_SOURCES.md`). None has been done.
- [ ] Physical-device checks of notifications, biometrics, HealthKit, widgets
      and offline launch on iOS and Android.
- [ ] Accessibility, localization and security audits.
- [ ] AI assistant has no clinician-reviewed evaluation set.
