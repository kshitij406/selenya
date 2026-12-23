# Play Store submission checklist

Steps that still need a person with a Google account and legal judgment.
They describe the Flutter app in `mobile/`.

**Android has no Health Connect.** Play rejected the declaration for a personal
developer account, so the permissions and import button were removed
(`f8bb1a4`). Do not submit a Health Connect declaration.

## Steps

1. **Back up the release keystore** before anything else:
   the keystore and `key.properties` (both gitignored). Store them in a password
   manager or encrypted storage off this machine. The update must be signed with
   the same upload key as before. With Play App Signing, Google can reset a lost
   upload key on request. Without it, the listing can never be updated.
2. **Host the privacy policy at a public URL.** For example
   `https://github.com/team-blackreef/selenya/blob/main/PRIVACY_POLICY.md`, or
   GitHub Pages. The page must show the current text before you submit.
   At release, update the live policy page on the `gh-pages` branch with
   `PRIVACY_POLICY.md`. Its line about age and its date have changed.
3. **Create a Play Console developer account** ($25, identity verification can
   take days). A personal account is why Health Connect was rejected.
4. **Create the listing:** name Selenya, category Health & Fitness, free.
5. **Store assets:**
   - descriptions: `docs/STORE_LISTING_COPY.md`;
   - app icon: `docs/logo/google-play-512.png`;
   - feature graphic 1024×500, not yet made;
   - at least 2 phone screenshots, see `docs/store-screenshots/`.
     These still show the old logo; retake them after the redesign.
6. **Content rating:** answer the IARC questionnaire honestly, including the
   AI assistant and no ads.
7. **Data Safety form:** use `docs/PLAY_CONSOLE_SUBMISSION_DATA.md`. The answers
   differ from those of the earlier version.
8. **Target audience:** not directed at children (see `PRIVACY_POLICY.md`).
9. **Build and upload the signed AAB.** The version code in `mobile/pubspec.yaml`
   (the number after `+`) must be higher than the last upload. With the key in
   place (see the README):
   ```sh
   cd mobile
   flutter build appbundle
   ```
   Output: `mobile/build/app/outputs/bundle/release/app-release.aab`.
10. **Enroll in Play App Signing** if the listing is not enrolled yet.
11. **Submit for review.** The first review is the slowest.

iOS has its own App Store process and needs a Mac.
