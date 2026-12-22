# Architecture

Selenya is a local-first cycle, fertility, pregnancy and perimenopause tracker.
React and TypeScript hold the UI and the deterministic health engines.
Capacitor embeds the bundled web app in iOS and Android shells. The app is not
a hosted site: the bundle ships inside the app and works offline.

## Layout

```text
app/src
├── screens/, components/   UI (Today, logger, reports, onboarding, settings)
├── engine/                 cycle, forecast, pregnancy, TTC, perimenopause,
│                           patterns, reminders, safety (pure functions)
├── db/                     Dexie schema, field encryption, export/import
├── crypto/                 passphrase export and backup key derivation
├── native/                 typed bridges: vault, biometrics, health import,
│                           notifications, widgets, report export
├── lib/                    assistant (BYO key), backup relay, partner sharing
├── content/                bundled educational text
└── state/                  Zustand stores
app/ios, app/android        Capacitor shells and native plugins (Swift, Java)
workers/backup              zero-knowledge backup relay (Cloudflare Worker + R2)
workers/reminders           opt-in generic email reminders
workers/oauth-callback      OAuth redirect and app-link association files
```

## Data

- Logs and derived insights are device-owned. The store is Dexie (IndexedDB).
- Every record is AES-256-GCM encrypted before it is written
  (`db/encryption.ts`). The key lives in Keychain (iOS) or Keystore (Android);
  the browser build keeps it in local storage, which is weaker.
- `HealthProfile` (durable context and consent ledger) is separate from dated
  `DailyLog` entries. Onboarding never turns a preference into a dated event.
- Exports are plain or passphrase-encrypted JSON. Neither needs an account.
- Optional backup and partner sharing send only client-encrypted blobs to the
  relay, which cannot read them.
- Not done: a native encrypted SQLite store (see `TODO.md`).

## Native services

| Service | iOS | Android |
|---|---|---|
| Secret vault | Keychain | Keystore |
| Biometrics | LocalAuthentication | BiometricPrompt |
| Health import | HealthKit (periods) | **none** |
| Reminders | UserNotifications | Capacitor local notifications |
| Widgets | WidgetKit | App Widgets |

**Android has no Health Connect.** Play rejected the declaration for a personal
developer account, so the manifest permissions, intent filters and the Settings
import button were removed (commit `f8bb1a4`). The Java import code remains in
`LunaraNativePlugin.java` but is unreachable. HealthKit on iOS is unchanged.

No bridge returns more health data than the calling screen needs.

## Onboarding

`screens/Onboarding.tsx` builds a step queue from the current draft and rebuilds
it when a branching answer changes, so no earlier answer leaves an incompatible
claim behind.

- Shared steps: name, birth year (13+ minimum, age bands), local-storage
  consent. The primary mode (cycle, TTC, pregnancy, perimenopause) selects the
  path.
- Pregnancy collects the dating source, date and number of babies. It
  suppresses cycle forecasts.
- Hormonal contraception skips natural-cycle history and pauses the fertility
  forecast.
- Cycle history takes up to three period starts. A blank is missing data,
  spotting is never seeded as a period, and logged cycles replace the stated
  baseline.
- Under-18 profiles never see the assistant step.
- Completion writes the profile, then period starts, then any API key to the
  vault, and sets the onboarding-complete flag last, so an interrupted save is
  not mistaken for finished setup.
- Consent purposes are separate: local storage, assistant sharing, health
  import and notifications. OS permissions are requested just in time.

## Optional network features

All are off until the user enables them.

- **AI assistant:** bring your own key for Anthropic, OpenAI or OpenRouter
  (free-tier models only). Keys go to the native vault, never the database or a
  backup. Only the categories the user ticks for that message are sent.
  Urgent-message interception runs before any provider call.
- **Backup:** AES-GCM with a key derived from a recovery code. A lost code means
  lost data.
- **Partner sharing:** read-only mirror through the same relay with a separate
  code namespace. Push and pull are manual.
- **Reminders email:** generic text only, no health terms.

## What cannot work on one offline phone

Cross-device sync, recovery after losing every key copy, cloud AI without a
network, remote push without Apple/Google, and store distribution without
signing and review accounts. Bundled content does not update itself.

## Build

```sh
pnpm install
pnpm test
pnpm build                              # type-check + web bundle
pnpm --filter @selenya/app native:sync  # native bundle into iOS/Android
```
