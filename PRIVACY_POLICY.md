# Selenya Privacy Policy

**Last updated:** 2026-12-23

Selenya is a local-first menstrual and reproductive health tracker. This policy
says what data the app handles and where it goes. If anything here does not match
what the app does, please open an issue at
[github.com/team-blackreef/selenya](https://github.com/team-blackreef/selenya).

## The short version

- What you log is stored encrypted on your device. Selenya has no accounts and
  no server that collects your data.
- Your data leaves the device only when you use one of these: the AI assistant,
  or sharing, printing or saving a file or report. Restoring a cloud backup, and
  deleting one, also contacts the backup server you chose.
- There are no ads, analytics, crash reporting or tracking identifiers.

## Data stored on your device

- Daily logs: flow, basal body temperature, ovulation and pregnancy tests,
  symptoms, mood, intimacy, sleep, weight, steps, medication and notes
- Your health profile, contraception history, settings and bookmarks
- Predictions, which are worked out from the above
- A PIN, if you set one, stored as a salted PBKDF2 hash
- An API key for the AI assistant, if you add one

Records are encrypted with AES-256-GCM. The key, and any API key, are protected by
the Android Keystore or the iOS Keychain. The app is excluded from Android's
automatic backup. We have no copy and cannot recover your data if you lose the
device.

Two things are kept outside the encrypted database, in the app's private storage,
because the system has to show them while Selenya is closed:

- **Home screen widget (Android):** a short summary, such as your cycle day and
  the estimated next period. Anyone who can see your home screen can read the
  widget if you place one.
- **Reminders:** the times and the text shown. The text is generic and names no
  symptom, period or cycle phase.

### If you used an earlier version on Android

The first start after the update copies your data into a new database. The old
one stays on the device, still encrypted, until you uninstall the app. "Delete
all data" destroys its key, so it can no longer be read.

## Health data from other apps

On Android, Selenya does not read from or write to Health Connect or any other
health service. The iPhone version cannot import from Apple Health yet.

## Optional: AI assistant

Off until you add your own API key for Anthropic, OpenAI or OpenRouter. It stays off
for people under 18 and when Selenya does not know your age. A key you saved before
stays on your device, unused, until you remove it.

- When you send a message, the message, the earlier messages in that chat and the
  tracker categories you ticked go straight from your device to the provider you
  chose. There is no Selenya server in between.
- Beside the message box Selenya names the company that gets your messages, and asks
  you not to include anything you need to keep private.
- OpenRouter passes your messages to the company that runs the model you choose.
- Selenya does not save the chat. It is gone when you close the assistant.
- Your key is sent only to that provider.
- The provider handles what you send under its own terms and privacy policy.
  Please read them first.

## Optional: restoring a cloud backup

Earlier versions could save an encrypted backup to a server whose address you
entered. This version can restore or delete such a backup but cannot make a new
one.

- The backup was encrypted on your device with a key made from your recovery code
  (PBKDF2 and AES-256-GCM). The server cannot read it.
- The server receives an ID derived from the code, never the code itself, and
  sees your IP address, as any server does.
- Without the recovery code, nobody can open the backup.

## Partner sharing

This version cannot share data with a partner. If you used it in an earlier
version, an encrypted copy may still be on the server you used. "Delete the shared
copy" in Settings asks that server to delete it, and so does "Delete all data". A phone that was showing a partner's data keeps
showing it, read-only, until its data is deleted.

## Export, reports and deletion

- **Export:** Settings can save your data as a file, either protected with a
  passphrase or plain. Anyone who gets a plain file can read it. A copy stays in the
  app's private temporary folder until Selenya next starts or you delete all data.
- **Reports:** these are made on your device. When you print, save or share one, it
  goes to the printer or app you choose.
- **Delete all data** in Settings erases the records and keys on your device. It
  also asks your backup server to delete your backup and partner copy, and tells
  you if one could not be deleted.
- **Uninstalling** removes what is on the device, but not a copy on a backup
  server. Use "Delete all data" first if you have one.

## Children

Selenya is not directed at children. Setup needs a birth year that shows you are at
least 13. Selenya goes by the year alone, so you can start in the year after you turn
13.

## Open source

The code is public at
[github.com/team-blackreef/selenya](https://github.com/team-blackreef/selenya) under
AGPL-3.0. Selenya is a fork of
[Lunara](https://github.com/Blueturboguy07/lunara).

## Changes and contact

If this policy changes, so does the date at the top. Earlier versions are in the
repository's history. Questions:
[open an issue](https://github.com/team-blackreef/selenya/issues), or use the email
link under "About & contact" in Settings.
