# Selenya

Local-first cycle, fertility, pregnancy and perimenopause tracker. React +
Vite + Capacitor (iOS/Android). Fork of Lunara, AGPL-3.0. Being ported to
Flutter; `app/` is the behaviour reference and will be deleted afterwards.

## Layout
- `app/`: web app (`src/engine` pure health logic, `src/db`, `src/native`
  bridges) plus `ios/` and `android/` projects. Package `@selenya/app`.
- `mobile/`: the Flutter port. `PROGRESS.md` and `port_status.json` say what is
  ported and what comes next.
- `workers/`: Cloudflare Workers (`backup`, `reminders`, `oauth-callback`).
- `docs/`: `ARCHITECTURE.md`, `HEALTH_SOURCES.md`, store listing files.
- `TODO.md`: known gaps.

## Commands (pnpm workspace, run from the root)
- `pnpm install --frozen-lockfile`, `pnpm test`, `pnpm build`, `pnpm dev`
- `pnpm --filter @selenya/app native:sync` after changes the shells must see.
- Baseline: 27 test files / 210 tests, all must pass. Do not use npm in
  `workers/`; pnpm owns the lockfile.
- Flutter port: `bash mobile/tool/check.sh` (format check, analyze, tests).

## Rules that protect users
- Keep the application ID `app.lunara.mobile`.
- Never weaken encryption (AES-256-GCM records, Keychain/Keystore keys, client
  encrypted backups).
- Never log health data, not even in debug output or error messages.
- Never touch signing files: `app/android/key.properties`, `app/android/keystores/`,
  signing config in `build.gradle`. Never read or print `.env*` contents.
- Android has no Health Connect (removed for Play review). HealthKit on iOS
  stays. Do not re-add the permissions.
- Predictions stay non-diagnostic: ranges, "estimate" wording, never a safe-day
  or contraception claim. Run the fuzz audit when editing `src/engine`.
- `PRIVACY_POLICY.md`, `CHANGELOG.md`, `LICENSE` and the Lunara attribution
  stay.
