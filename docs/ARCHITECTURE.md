# Architecture

Selenya is a local-first cycle, fertility, pregnancy and perimenopause tracker.
The app is written in Flutter and works offline. The React and Capacitor app it was
ported from is still in `app/`, as the reference for its behaviour.

## Layout

```text
mobile/lib
├── domain/      health logic: forecasts, pregnancy, trying to conceive,
│                perimenopause, reminders, safety, bundled text. Pure Dart
├── data/        encrypted database, export and import, backup restore,
│                moving the original app's data, AI assistant client
├── services/    the phone: vault, biometrics, notifications, widget, PDF, files
├── app/         start-up, state (Riverpod), pages (go_router), PIN lock
└── ui/          theme, components, screens
mobile/android   Kotlin side of the services
mobile/ios       Swift side of the services
mobile/test      tests, and results recorded from the original app
workers/backup   stores encrypted backups (Cloudflare Worker and R2)
app/             the original app, for reference
```

`workers/reminders` and `workers/oauth-callback` belong to the original. The Flutter app
does not use them.

## Data

- Each record is encrypted with AES-256-GCM before it reaches the database (SQLite,
  through Drift). The encryption is tied to the record's kind and ID, so records cannot
  be swapped unnoticed.
- The database key is random and is protected by the Android Keystore or the iOS
  Keychain. If the key is missing while records exist, the app stops instead of making a
  new one.
- `HealthProfile` (lasting context and consent) is separate from dated `DailyLog`
  entries. A preference never becomes a dated entry.
- Exports are plain JSON, or encrypted with a passphrase (PBKDF2). They hold no PIN, code
  or key.
- The widget summary and the reminder texts are outside the database, because the system
  shows them while the app is closed.

## Moving from the original app (Android)

On the first start after the update, a hidden WebView reads the original's database and
hands the records over still encrypted. The app decrypts them with the existing key,
writes them in one transaction, reads them back and compares. Only then is the move marked
as done, so a start that was cut short begins again. If anything fails, the app says so
and never opens empty. The original's data is only read. See
`mobile/lib/data/legacy_migration.dart` and `LegacyWebData.kt`.

## Phone services

| Service | Android | iPhone |
|---|---|---|
| Secrets | Keystore | Keychain |
| Unlock | BiometricPrompt | Face ID or Touch ID |
| Reminders | Local notifications, not exact to the minute | The same |
| Widget | App widget | Not yet |
| Reports | System print dialog | System print dialog |
| Health import | **None** | Not yet |

Google Play rejected Health Connect for a personal developer account, so Android has
none. Do not add its permissions back.

## Onboarding

- Setup asks for a name, a birth year (certainly 13 or older) and consent to store data on the
  device. The chosen mode decides the steps after that.
- Pregnancy pauses cycle forecasts. Hormonal contraception pauses the fertility forecast.
- A blank answer is missing data. Logged cycles replace the stated cycle length.
- The AI assistant is off for people under 18 and when the age is not known
  (`domain/assistant_age.dart`). A saved key stays on the phone. Setup, Your details and the assistant share one age rule
  (`domain/age.dart`): only the birth year is known, so someone counts as 13 or 18 from the year after. Setup is never asked again, so a
  phone that is set up keeps a year that was allowed before.
- The "finished" mark is saved last, so a save that was cut short is not mistaken for a
  finished setup.

## Network use

There is none until the user asks for it. All addresses must use https.

- **AI assistant:** the user's own key for Anthropic, OpenAI or OpenRouter (free models
  only). Only the categories ticked for a message are sent. Messages that sound urgent
  are answered on the device and not sent.
- **Cloud backup:** restore and delete only.
- **Partner sharing:** none. A copy shared earlier can be deleted.

## Builds

GitHub Actions checks every push on Linux (`checks.yml`) and builds an unsigned iPhone
app when the app changes (`ios.yml`). The simulator tests in `ios.yml` run only when
started by hand. See the [README](../README.md) for local builds and signing.
