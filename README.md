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
companion.** Core tracking works without an account or a Selenya-hosted user
database. Backup, reminders by email and the AI assistant send data only after
you turn them on.

> **Work in progress.** Selenya is not on the App Store, and there is no
> installer. You build it from this repository. Do not rely on it as your only
> record of your health data.

Selenya is an open-source alternative to Flo®. It is not affiliated with,
endorsed by, or connected to Flo Health Inc.

## Setup

You need [Git](https://git-scm.com/downloads), [Node.js LTS](https://nodejs.org/en/download)
and pnpm (`npm install -g pnpm`).

```sh
git clone https://github.com/kshitij406/selenya.git
cd selenya
pnpm install
pnpm dev        # run the app in a browser
```

The browser build keeps your data on the device but has no widgets,
notifications or Health import.

To run on a phone, build the native bundle and open the platform project. Re-run
`native:sync` after every code change, because the native shells load a copied
bundle.

```sh
pnpm --filter @selenya/app native:sync     # type-check, build, copy into iOS and Android
pnpm --filter @selenya/app native:ios      # opens Xcode (macOS only)
pnpm --filter @selenya/app native:android  # opens Android Studio
```

| Phone | Computer | Tool |
|---|---|---|
| iPhone | Mac | Xcode (a free Apple ID works, the app expires after 7 days) |
| Android | Mac or Windows | Android Studio, with USB debugging on |
| iPhone | Windows | not possible, Apple only allows iOS builds on macOS |

In Xcode, pick your Apple ID under *Signing & Capabilities*. If the bundle
identifier is unavailable, change it to one unique to you.

## Tests

```sh
pnpm test    # unit tests
pnpm build   # type-check and web build
```

The cycle engine has a seeded fuzz audit (`app/src/engine/estimateAudit.test.ts`)
that must stay at zero violations. Run `pnpm test` before touching any
prediction math.

## Structure

- `app/`: React/Vite app plus the Capacitor iOS and Android projects
- `workers/backup/`: zero-knowledge backup relay (Cloudflare Worker + R2)
- `workers/reminders/`: opt-in generic email reminders (no health terms, ever)
- `workers/oauth-callback/`: OAuth redirect and app-link association files
- `docs/ARCHITECTURE.md`: how it fits together
- `docs/HEALTH_SOURCES.md`: medical sources and prediction reasoning
- `TODO.md`: known gaps

## Privacy and security

- **Encrypted at rest.** Every record is AES-256-GCM encrypted before it is
  written to the local database, so a raw database dump or device backup shows
  ciphertext.
- **Where the key lives.** On iOS and Android it is in the Keychain or Keystore,
  never in the database or an export. The browser build keeps it in local
  storage, which only defends against casual inspection.
- **PIN lock** has brute-force backoff: 30 seconds after 5 failures, doubling up
  to 5 minutes.
- **Your data, your copy.** Settings can export a plain or passphrase-encrypted
  JSON file and import either. No account or network needed.
- **Backup** stores only a client-encrypted blob. Lose the recovery code and the
  backup is unrecoverable.
- **The AI assistant is optional and bring-your-own-key** (Anthropic, OpenAI or
  OpenRouter free-tier models only). Selenya ships no shared key. Keys live in
  the Keychain or Keystore, never in the database or a backup. Only the
  categories you tick for a message are sent. For a personal build you can copy
  `app/.env.example` to `app/.env.local` (gitignored) to prefill an OpenRouter
  key. Never do that for a build you give to anyone else.
- Health import is iOS only (Apple Health). Android has no Health Connect.

See [PRIVACY_POLICY.md](PRIVACY_POLICY.md).

## Disclaimer

Selenya is not a medical device and does not diagnose, treat, cure or prevent
any condition. Predictions are estimates for information only and must not be
used to prevent pregnancy.

## Licence and attribution

AGPL-3.0, see [LICENSE](LICENSE). Selenya is a fork of
[Lunara](https://github.com/Blueturboguy07/lunara) by Blueturboguy07. The cycle
prediction core is ported from [Mensinator](https://github.com/EmmaTellblom/Mensinator) (MIT).
