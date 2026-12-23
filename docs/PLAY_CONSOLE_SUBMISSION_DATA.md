# Play Console submission data

Answers for the Play Console forms about data, checked against the Flutter app's
code on 2026-12-22. Nothing here submits anything. Google changes its definitions,
so read the help text beside each question before you answer.

## Data Safety form

In this form, "collected" means sent off the device, even when it goes to someone
else's server. Data that stays on the device is not collected.

**Does your app collect or share any of the required user data types?** Yes, only
because of the optional AI assistant.

| Data type | Collected | Shared | Optional | Why |
|---|---|---|---|---|
| Health info | Yes | No* | Yes | Tracker categories the user ticks are sent with a message to the AI provider they chose |
| Other user-generated content (notes) | Yes | No* | Yes | Sent only if the user ticks the notes category |
| Other in-app messages | Yes | No* | Yes | The chat with the AI assistant |

Purpose for all: app functionality. Not processed only in memory, because the
provider decides how long it keeps them.

\* Google does not count a transfer as sharing when the user starts it and expects
it. The assistant sends only what the user ticks and submits, with their own key.
If you prefer the cautious answer, declare them all as shared.

**Not collected:**

- Everything else that is logged. It stays on the device.
- Email address. The app has no email reminders.
- Backups. The app cannot make one. It can download or delete one made by an
  earlier version, and then sends only an ID derived from the recovery code.
- Partner copies. The app cannot make or update one.
- Diagnostics, identifiers, location, contacts and photos.

**Is all user data encrypted in transit?** Yes. The AI providers and the backup server
are reached over HTTPS only.

**Can users ask for their data to be deleted?** Yes. "Delete all data" in Settings
erases the device and asks the backup server to delete the user's copies. There is
no account.

**Privacy policy URL:** the hosted `PRIVACY_POLICY.md`.

### What changes from the earlier answers

- Remove fitness data imported from Health Connect.
- Remove email address.
- Remove health info shared by partner sharing.
- Health info and notes are now optional, for the assistant only.

## Health Connect

Do not submit a Health Connect declaration, and remove an earlier one. The app has
no `android.permission.health.*` permission and no Health Connect intent filter.

## Permissions in the release build

| Permission | Why |
|---|---|
| `INTERNET` | AI assistant, and restoring or deleting a backup |
| `USE_BIOMETRIC`, `USE_FINGERPRINT` | Unlocking with a fingerprint or face |
| `POST_NOTIFICATIONS`, `VIBRATE` | Reminders |
| `RECEIVE_BOOT_COMPLETED` | Keeps reminders and the widget after a restart |

`SCHEDULE_EXACT_ALARM`, which the earlier version had, is gone.

## Other forms

- **Target audience:** 13 and over. Setup goes by birth year, so it refuses anyone
  who could still be 12.
- **Ads:** none.
- **Health apps declaration:** period tracking and reproductive health. Not a
  medical device.
