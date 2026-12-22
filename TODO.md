# TODO

Known gaps, checked against the Flutter app on 2026-12-22. Order is rough priority.
`mobile/PROGRESS.md` lists the smaller faults kept from the original app.

## Before the Android release

- [ ] Tell people who update what changed: no partner sharing, no new cloud backups.
- [ ] Set up release signing with the existing upload key.
- [ ] Try the update on a physical Android phone.
- [ ] Take new store screenshots. The current ones show the old design and logo.

## After the Android release

- [ ] Apple Health import on iPhone.
- [ ] Home screen widget on iPhone.
- [ ] Hide the page in the iPhone app switcher when a PIN is set. On Android this needs
      version 13 or later.
- [ ] Delete the original app's encrypted database, once the move has proved itself.

## Features

- [ ] Creating cloud backups and sharing with a partner. Both were left out of the port.
- [ ] Missing flows: postpartum, pregnancy loss, appointments and tests, deeper trying to
      conceive guidance, perimenopause surgery and hormone therapy.
- [ ] No history of edits to logged values.
- [ ] The minimum age is 13 everywhere. There are no regional rules.

## Validation

- [ ] Clinical and editorial review of safety rules, forecasts and bundled text
      (`docs/HEALTH_SOURCES.md`). None has been done.
- [ ] Face ID, printing and reminders on an iPhone. The simulator tests have never run.
- [ ] TalkBack and VoiceOver, translation, and an outside security audit.
- [ ] The AI assistant has no test set reviewed by a clinician.
