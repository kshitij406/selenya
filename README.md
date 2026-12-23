<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/selenya-wordmark-dark.svg">
    <img src="docs/logo/selenya-wordmark-light.svg" alt="Selenya" width="294">
  </picture>
</h1>

> A fork of [Blueturboguy07/lunara](https://github.com/Blueturboguy07/lunara),
> published under the same AGPL-3.0 licence. See the commit history and
> [CHANGELOG.md](CHANGELOG.md) for what changed.

**An open-source, local-first cycle, fertility, pregnancy and perimenopause
companion.** No account and no server that collects your data. What you log stays
encrypted on your device unless you share it or use the optional AI assistant.

> **Work in progress.** Selenya is not on the App Store, and on Google Play only
> in closed testing. Do not rely on it as your only record of your health data.

> **Moving to Flutter.** The app in `mobile/` replaces the React and Capacitor app
> in `app/`, which stays as the reference until the move is finished.

Selenya is an open-source alternative to Flo®. It is not affiliated with,
endorsed by, or connected to Flo Health Inc.

## Setup

You need [Git](https://git-scm.com/downloads) and
[Flutter](https://docs.flutter.dev/get-started/install) 3.50. Android also needs
Android Studio for its SDK.

```sh
git clone https://github.com/team-blackreef/selenya.git
cd selenya/mobile
flutter pub get
flutter run        # on a connected phone or an emulator
```

| Phone | Computer | How |
|---|---|---|
| Android | Windows, Mac or Linux | `flutter run`, with USB debugging on |
| iPhone | Mac | `flutter run`, after picking your Apple ID in Xcode |
| iPhone | Windows | Install the unsigned app from the *iPhone build* workflow with Sideloadly. A free Apple ID works, but the app expires after 7 days |

The unsigned iPhone app has no widget and no Apple Health import.

### Release build for Google Play

Put `key.properties` and the upload keystore it names in `mobile/android/`. Git
ignores both. Then run `flutter build appbundle` in `mobile/`. Without the key the
build stops, so a bundle can never carry the wrong signature.

## Tests

```sh
bash mobile/tool/check.sh    # format, analysis and all tests
```

GitHub runs the same checks on every push. The prediction engine is compared with
recorded results of the original, including its seeded fuzz audit. The original
app and the Workers use pnpm: `pnpm install`, then `pnpm test`.

## Structure

- `mobile/`: the Flutter app for Android and iPhone
- `app/`: the original React and Capacitor app, for reference
- `workers/`: Cloudflare Workers of the original app. `backup` still serves
  restoring and deleting cloud backups
- `docs/ARCHITECTURE.md`: how it fits together
- `docs/HEALTH_SOURCES.md`: medical sources and prediction reasoning
- `TODO.md`: known gaps

## Privacy and security

- **Encrypted at rest.** Every record is encrypted with AES-256-GCM. The key is
  protected by the Android Keystore or the iOS Keychain and is never in an export.
- **Outside the encrypted database:** the short summary on the Android widget and
  the neutral text of reminders.
- **PIN lock** with waiting times: 30 seconds after 5 wrong PINs, doubling up to 5
  minutes. A fingerprint or face can unlock the app too.
- **Your data, your copy.** Settings exports a plain or passphrase-protected file
  and imports either.
- **Cloud backups** from the original app can be restored or deleted. This app does
  not make new ones.
- **The AI assistant is optional** and needs your own key for Anthropic, OpenAI or
  OpenRouter (free models only). Only the categories you tick for a message are
  sent.
- **No health import on Android.** Selenya does not use Health Connect.

See [PRIVACY_POLICY.md](PRIVACY_POLICY.md).

## Disclaimer

Selenya is not a medical device and does not diagnose, treat, cure or prevent
any condition. Predictions are estimates for information only and must not be
used to prevent pregnancy.

## Licence and attribution

AGPL-3.0, see [LICENSE](LICENSE). Selenya is a fork of
[Lunara](https://github.com/Blueturboguy07/lunara) by Blueturboguy07. The cycle
prediction core is ported from [Mensinator](https://github.com/EmmaTellblom/Mensinator) (MIT).
