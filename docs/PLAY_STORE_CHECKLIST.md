# Play Store submission checklist

Steps that still need a person with a Google account and legal judgment.
The app builds a correctly signed release AAB; tests, type-check and web build
pass.

**Android has no Health Connect.** Play rejected the declaration for a personal
developer account, so the permissions and import button were removed
(`f8bb1a4`). Do not submit a Health Connect declaration. HealthKit on iOS is
unaffected. `TODO.md` lists the store documents that still need updating.

## Steps

1. **Back up the release keystore** before anything else:
   `app/android/keystores/selenya-release.keystore` and
   `app/android/key.properties` (both gitignored). Store them in a password
   manager or encrypted storage off this machine. If the keystore is lost,
   Google cannot reissue it and the listing can never be updated.
2. **Host the privacy policy at a public URL.** For example
   `https://github.com/kshitij406/selenya/blob/main/PRIVACY_POLICY.md`, or
   GitHub Pages. Fix its Health Connect text first (see `TODO.md`).
3. **Create a Play Console developer account** ($25, identity verification can
   take days). A personal account is why Health Connect was rejected.
4. **Create the listing:** name Selenya, category Health & Fitness, free.
5. **Store assets:**
   - descriptions: `docs/STORE_LISTING_COPY.md` (edit first);
   - app icon: `docs/logo/google-play-512.png`;
   - feature graphic 1024×500, not yet made;
   - at least 2 phone screenshots, see `docs/store-screenshots/`.
     These still show the old logo; retake them after the redesign.
6. **Content rating:** answer the IARC questionnaire honestly, including the
   AI assistant and no ads.
7. **Data Safety form:** use `docs/PLAY_CONSOLE_SUBMISSION_DATA.md`, minus the
   Health Connect rows.
8. **Target audience:** not directed at children (see `PRIVACY_POLICY.md`).
9. **Build and upload the signed AAB.** Rebuild after any code change:
   ```sh
   cd app/android
   JAVA_HOME="/c/Program Files/Android/Android Studio/jbr" GRADLE_USER_HOME=.gradle ./gradlew bundleRelease
   ```
   Output: `app/android/app/build/outputs/bundle/release/app-release.aab`.
10. **Enroll in Play App Signing** when prompted. For App Links verification,
    take the SHA-256 fingerprint from the Play App Signing dashboard, not the
    local upload keystore (`workers/oauth-callback/README.md`,
    `ANDROID_SHA256_CERT_FINGERPRINTS`).
11. **Submit for review.** The first review is the slowest.

iOS has its own App Store process and needs a Mac.
