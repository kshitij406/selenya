# Screens: the full inventory

This list is how we prove the redesign lost nothing. Tick a box only after the item was opened and checked in the app.
Paths are under `mobile/lib/` (`screens/` = `ui/screens/`, `design/` = `ui/design/`, `components/` = `ui/components/`). Line numbers are from `design` at 24754f0.

Each line: what it is | now | new: page / section | setting key or data. "(unclear)" means see the last section. "(not reachable)" means the code is there but the app cannot show it today.

Marks: `[x]` seen on the emulator (or, for removals and "Wording to fix", checked in the code). `[t]` not opened, but a passing test checks it (the file is named). `[ ]` neither; the line says why.
Counts: 271 `[x]`, 171 `[t]`, 86 `[ ]`. The 26 lines under "In the pictures but not in the app" are not counted.

## App shell, start and lock (`app/app.dart`, `app/router.dart`, `screens/update_notice.dart`, `screens/support_prompt.dart`)

- [ ] Loading screen "Loading Selenya" | now: app/app.dart:112 | new: System / Loading | (code only: ui/design/loading.dart, app/app.dart)
- [x] "Moving your data to the new version" | now: app/app.dart:109 | new: System / Loading | old app data
- [t] App locks when sent to the background, if a PIN is set | now: app/app.dart:57 | new: System / Unlock | pinHash (test: main_flows_test.dart)
- [ ] Back button does nothing while locked | now: app/app.dart:83 | new: System / Unlock | (code only: app/app.dart didPopRoute)
- [t] Pages hidden in the app switcher while a PIN is set | now: app/app.dart:100 | new: Privacy and lock / status only, no switch | pinHash (test: fixes_test.dart)
- [x] Follows the phone's light or dark mode (DESIGN.md also asks for a manual choice, which does not exist) | now: app/app.dart:70 | new: none | (now also a choice in You / Appearance)
- [t] First run goes to Setup, and cannot be left until done | now: app/router.dart:80 | new: Setup | onboarded (test: main_flows_test.dart)
- [x] Tab bar: Summary, Calendar, Cycles | now: design/floating_tab_bar.dart:12 | new: tab bar |
- [x] Tab bar button "Log today" (partner view: "See today's log") | now: app/router.dart:188 | new: tab bar | today's log
- [ ] Tap the current tab again to scroll to top | now: app/router.dart:126 | new: tab bar | (code only: app/router.dart _select)
- [x] Round back button on sub pages | now: components/basics.dart:242 | new: every sub page |
- [x] Update notice "Selenya has been rebuilt", shown once, button "Got it" | now: screens/update_notice.dart:14 | new: System / Update notice |
- [x] Notice line: your data has moved, old copy stays encrypted | now: screens/update_notice.dart:22 | new: System / Update notice |
- [x] Notice line: no partner sharing (plus "delete the copy you shared" if shared) | now: screens/update_notice.dart:26 | new: System / Update notice | partnerShareCode
- [x] Notice line: no new cloud backups, export a file | now: screens/update_notice.dart:31 | new: System / Update notice |
- [x] Notice line: safer export files | now: screens/update_notice.dart:35 | new: System / Update notice |
- [x] Notice line: reminders can be a little late | now: screens/update_notice.dart:39 | new: System / Update notice |
- [ ] Notice line, only for a Claude subscription token: assistant needs a new key | now: screens/update_notice.dart:44 | new: System / Update notice | vault: Anthropic key (components_test.dart draws it but does not check its words)
- [x] Support sheet "Enjoying Selenya?", shown once on the first system back from a tab | now: app/router.dart:162, screens/support_prompt.dart:44 | new: System / Support sheet | supportPromptShown
- [x] Support sheet button "Rate on Play Store" (link) | now: screens/support_prompt.dart:55 | new: System / Support sheet |
- [x] Support sheet button "Support on Ko-fi" (link) | now: screens/support_prompt.dart:57 | new: System / Support sheet |
- [x] Support sheet "Not now" | now: screens/support_prompt.dart:72 | new: System / Support sheet |

## Startup error (`components/startup_error.dart`)

- [x] Heading "Startup interrupted" | now: components/startup_error.dart:62 | new: System / Startup error |
- [x] "Your data hasn't moved yet." with do-not-uninstall warning | now: components/startup_error.dart:67 | new: System / Startup error |
- [ ] "Selenya couldn't open." with "not deleted" text | now: components/startup_error.dart:68 | new: System / Startup error | (not opened; code: ui/components/startup_error.dart)
- [x] Button "Try again" / "Reload Selenya" | now: components/startup_error.dart:87 | new: System / Startup error |
- [x] List of unreadable records and what opening without them means | now: components/startup_error.dart:91 | new: System / Startup error | legacyUnreadable
- [ ] Extra warning when the PIN is one of them | now: components/startup_error.dart:97 | new: System / Startup error | pinHash, pinSalt (code only: ui/components/startup_error.dart)
- [x] Button "Continue without N records" | now: components/startup_error.dart:114 | new: System / Startup error | legacyUnreadable
- [t] "Technical detail", selectable text | now: components/startup_error.dart:126 | new: System / Startup error | (test: components_test.dart)

## Unlock (`screens/pin_lock.dart`)

- [x] Title "Enter PIN" | now: screens/pin_lock.dart:162 | new: Unlock |
- [t] Four dots showing digits entered, shake on a wrong PIN | now: screens/pin_lock.dart:166 | new: Unlock / petals | pinSalt, pinHash (test: main_flows_test.dart)
- [x] Number pad 0 to 9 and Delete | now: screens/pin_lock.dart:222 | new: Unlock |
- [t] Button "Unlock with Face ID" / "Unlock with biometrics" / "Checking…" | now: screens/pin_lock.dart:204 | new: Unlock | biometricLock (test: native_services_test.dart)
- [t] Biometric prompt opens by itself | now: screens/pin_lock.dart:46 | new: Unlock | biometricLock (test: native_services_test.dart)
- [t] Error "Biometric unlock was unavailable. Use your PIN." | now: screens/pin_lock.dart:107 | new: Unlock | (test: native_services_test.dart)
- [t] "Too many attempts. Try again in Ns." (5 fails, 30 s doubling to 300 s) | now: screens/pin_lock.dart:216 | new: Unlock | pinFailCount, pinLockUntil (test: main_flows_test.dart)

## Setup (`screens/onboarding.dart`, `screens/onboarding_model.dart`, `screens/setup/`)

Frame
- [t] Back button on each step | now: screens/onboarding.dart:219 | new: Setup / frame | (test: onboarding_test.dart)
- [t] Skip button on optional steps | now: screens/onboarding.dart:1371 | new: Setup / frame | (test: onboarding_test.dart)
- [ ] Progress: chapter name, "N OF M", bar | now: screens/onboarding.dart:1420 | new: Setup / petals | (code only: ui/screens/setup/frame.dart, now petals)
- [t] Main button per step (text changes by step) | now: screens/onboarding.dart:259 | new: Setup / frame | (test: onboarding_test.dart)
- [t] "Please check" note for out-of-range numbers | now: screens/onboarding.dart:128 | new: Setup / errors | (test: onboarding_test.dart)

Welcome
- [t] Headline "A clearer map of your changing body.", art, "Build my baseline" | now: screens/onboarding.dart:293 | new: Setup / Welcome | (new headline "Welcome to Selenya") (test: onboarding_test.dart)
- [ ] Three principles: Local, Explainable, Optional | now: screens/onboarding.dart:1773 | new: Setup / Welcome | (code only: ui/screens/setup/about.dart, reworded)
- [ ] "Educational estimates only, not diagnosis or birth control." | now: screens/onboarding.dart:318 | new: Setup / Welcome | (code only: ui/screens/setup/about.dart)

Name, birth year, privacy, goal
- [t] Name or nickname field (optional), Skip | now: screens/onboarding.dart:338 | new: Setup / Name | profile.displayName (test: onboarding_test.dart)
- [t] Birth year field, live "N years old" / "Age 13 or older" (13 to 100) | now: screens/onboarding.dart:374 | new: Setup / Birth year | birthYear, profile.birthYear (test: onboarding_test.dart)
- [ ] "Why we ask" note | now: screens/onboarding.dart:397 | new: Setup / Birth year | (code only: ui/screens/setup/about.dart)
- [ ] Privacy cards: Core tracking (Local), Cloud account (Off), AI (Ask first) | now: screens/onboarding.dart:414 | new: Setup / Privacy | (code only: ui/screens/setup/about.dart)
- [ ] Under-18 notice: AI setup hidden | now: screens/onboarding.dart:438 | new: Setup / Privacy | age notice is (code only: setup/about.dart; hiding the AI step is tested)
- [t] Consent tick "Store my selected health information locally" | now: screens/onboarding.dart:1996 | new: Setup / Privacy | consentLedger local-health-storage (test: onboarding_test.dart)
- [t] Link "Read the full privacy policy" | now: screens/onboarding.dart:451 | new: Setup / Privacy | (test: onboarding_test.dart)
- [t] Goal: cycle, trying, pregnancy, perimenopause | now: screens/onboarding.dart:474, onboarding_model.dart:42 | new: Setup / Goal | goal, profile.goals, primaryGoal (test: onboarding_test.dart)

Cycle
- [t] Contraception question, 11 answers with explanations; Skip = prefer not to say | now: screens/onboarding.dart:482, onboarding_model.dart:69 | new: Setup / Contraception | profile.reproductive.contraception (test: onboarding_test.dart)
- [t] "Fertility forecast paused" step (hormonal methods) | now: screens/onboarding.dart:612 | new: Setup / Contraception follow-up | (test: onboarding_test.dart)
- [ ] Regularity: predictable, unpredictable, not sure | now: screens/onboarding.dart:524 | new: Setup / Cycle history | profile.cycle.regularity (code only: ui/screens/setup/cycle.dart)
- [ ] Apple Health card and import button, with result messages (not reachable: Health is unavailable) | now: screens/onboarding.dart:575 | new: Setup / Cycle history | health-import consent (iPhone only, not run: setup/cycle.dart)
- [t] Three recent period start dates, each with date picker and clear | now: screens/onboarding.dart:538 | new: Setup / Cycle history | writes daily logs with flow "medium" (test: onboarding_test.dart)
- [t] Usual cycle length (days) | now: screens/onboarding.dart:557 | new: Setup / Cycle history | cycleLength, profile.cycle.typicalCycleLength (test: onboarding_test.dart)
- [ ] Usual bleeding length (days) | now: screens/onboarding.dart:564 | new: Setup / Cycle history | profile.cycle.typicalPeriodLength (code only: ui/screens/setup/cycle.dart)

Pregnancy and trying
- [ ] Dating source choice, 5 options | now: screens/onboarding.dart:647, onboarding_model.dart:129 | new: Setup / Pregnancy date | profile.reproductive.pregnancyDating (only the default choice is tested; code: setup/pregnancy.dart)
- [t] Date picker for that source | now: screens/onboarding.dart:658 | new: Setup / Pregnancy date | pregnancyLMP, profile.reproductive.pregnancyLmp (test: onboarding_test.dart)
- [t] "How many babies are you expecting?" 1, 2, 3+ | now: screens/onboarding.dart:670 | new: Setup / Babies | profile.reproductive.numberOfBabies (test: onboarding_test.dart)
- [ ] "What this does not do" note | now: screens/onboarding.dart:677 | new: Setup / Pregnancy date | (code only: ui/screens/setup/pregnancy.dart)
- [ ] Month you started trying (month picker) | now: screens/onboarding.dart:698 | new: Setup / Trying since | profile.reproductive.tryingSince (code only: ui/screens/setup/pregnancy.dart)
- [ ] "Evidence, not certainty" note | now: screens/onboarding.dart:711 | new: Setup / Trying since | (code only: ui/screens/setup/pregnancy.dart)

Tracker and health
- [t] Tracking areas, 8 chips, "N areas selected" | now: screens/onboarding.dart:732 | new: Setup / What to track | tracking areas (test: onboarding_test.dart)
- [ ] Symptoms noticed today, 12 chips | now: screens/onboarding.dart:778 | new: Setup / Symptoms | profile.cycle.baselineSymptoms (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] "An unlogged day is treated as missing" note | now: screens/onboarding.dart:786 | new: Setup / Symptoms | (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Conditions, 11 options | now: screens/onboarding.dart:802 | new: Setup / Conditions | profile.conditions (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Cycle signals, 7 chips | now: screens/onboarding.dart:825 | new: Setup / Cycle signals | profile.cycle.abnormalities (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] "Any other changes?" 7 chips | now: screens/onboarding.dart:832 | new: Setup / Other changes | profile.cycle.hormonalSignals (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] "Seek urgent care for severe symptoms." warning | now: screens/onboarding.dart:839 | new: Setup / Cycle signals | (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Sleep impact yes/no/not sure | now: screens/onboarding.dart:861 | new: Setup / Sleep impact | profile.wellbeing.sleepImpact (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Skin impact | now: screens/onboarding.dart:867 | new: Setup / Skin impact | profile.wellbeing.skinImpact (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Energy impact | now: screens/onboarding.dart:873 | new: Setup / Energy impact | profile.wellbeing.activityImpact (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Mood changes to track, 6 chips | now: screens/onboarding.dart:883 | new: Setup / Mood | profile.wellbeing.mentalHealthSignals (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Sexual-wellbeing goals (only if that area chosen), 5 chips | now: screens/onboarding.dart:891 | new: Setup / Sexual wellbeing | profile.wellbeing.sexualWellnessGoals (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Typical day activity, 5 options | now: screens/onboarding.dart:965 | new: Setup / Movement | profile.wellbeing.activityLevel (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Wearable question, 6 chips | now: screens/onboarding.dart:971 | new: Setup / Wearable | profile.wellbeing.wearable (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] "Permission comes later" note (not reachable) | now: screens/onboarding.dart:978 | new: Setup / Wearable | (code only: ui/screens/setup/health.dart; onboarding_test.dart walks the page but does not check its words)
- [ ] Height and weight (optional, range checked) | now: screens/onboarding.dart:1004 | new: Setup / Measurements | profile.biometrics (code only: ui/screens/setup/health.dart)
- [ ] Sleep goals, 5 options, echoes your sleep answer | now: screens/onboarding.dart:1055 | new: Setup / Sleep goals | profile.wellbeing.sleepGoals (code only: ui/screens/setup/health.dart)

End
- [t] Summary step: Pregnancy or Cycle (Paused/Learning), Daily tracker, Pattern insights, Health profile | now: screens/onboarding.dart:1065 | new: Setup / Summary | (test: onboarding_test.dart)
- [ ] Note: conditions do not produce a condition result | now: screens/onboarding.dart:1116 | new: Setup / Summary | (code only: ui/screens/setup/finish.dart)
- [t] Assistant step (adults only): Anthropic or OpenAI | now: screens/onboarding.dart:1122 | new: Setup / Assistant | aiProvider (test: onboarding_test.dart)
- [ ] API key field, subscription-token error | now: screens/onboarding.dart:1165 | new: Setup / Assistant | vault: AI key; assistant-sharing consent field is tested; the token message in setup is (code only: setup/finish.dart)
- [ ] Model picker or field, key help text | now: screens/onboarding.dart:1180 | new: Setup / Assistant | aiModel, aiBaseUrl (code only: ui/screens/setup/finish.dart)
- [ ] Buttons "Connect later" / Skip | now: screens/onboarding.dart:1131 | new: Setup / Assistant | (code only: ui/screens/setup/finish.dart)
- [t] Finish step: "Ready to notice what changes.", not-contraception statement, "Enter Selenya" / "Securing your baseline…" | now: screens/onboarding.dart:1217 | new: Setup / Finish | onboarded (test: onboarding_test.dart)
- [t] Error "Could not finish setup. Please try again." | now: screens/onboarding.dart:148 | new: Setup / errors | (test: onboarding_test.dart)

## Summary (`screens/summary.dart`, `design/summary_screen.dart`, `screens/today_model.dart`)

- [x] Date line and "Summary" title | now: design/summary_screen.dart:85 | new: Summary |
- [x] Settings button | now: design/summary_screen.dart:87 | new: Summary / opens You |
- [x] Partner notice "Viewing … cycle · read-only" (only migrated viewer phones) | now: design/summary_modes.dart:16 | new: Summary / top | partnerViewerMode, partnerViewerLabel
- [ ] Safety notice above everything | now: design/summary_screen.dart:96 | new: Summary / top | today's safety answers (code only: ui/design/summary_screen.dart:96)
- [x] Week strip of day petals | now: design/summary_screen.dart:163 | new: Summary / Cycle card | logs
- [t] Cycle ring, drag or tap a day, centre answer and note | now: design/summary_screen.dart:175 | new: Summary / Cycle card | (test: cycle_ring_test.dart)
- [x] Ring centre "Estimates are Paused, log your last period" (stale) | now: design/summary_screen.dart:204 | new: Summary / Cycle card |
- [ ] Ring centre "Log your first period" | now: design/summary_screen.dart:209 | new: Summary / Cycle card | (code only: ui/design/summary_screen.dart:209)
- [t] Ring answers: Period, Fertile days, past the estimate, Period in, Any day, Period may start, Day N | now: design/summary_model.dart:204 | new: Summary / Cycle card | (test: screens_test.dart)
- [t] "Log period" liquid button / "Period logged" (hidden in partner view) | now: design/summary_screen.dart:186 | new: Summary / Cycle card | writes today's flow (test: main_flows_test.dart)
- [x] Start card "Let's pick this back up" or "Start with your dates" | now: design/summary_screen.dart:229, screens/today_model.dart:168 | new: Summary / notice |
- [ ] Late notice "A late estimate is not a diagnosis" | now: design/summary_screen.dart:238 | new: Summary / notice | (code only: ui/design/summary_screen.dart:238)
- [x] Trying card, opens Trying to conceive | now: design/summary_modes.dart:64 | new: Summary / Trying card | goal
- [x] Perimenopause card: score of 100, opens Perimenopause | now: design/summary_modes.dart:73 | new: Summary / Perimenopause card | logs
- [x] Fertile days card: range, or Hidden (hormonal) or Unknown | now: design/summary_screen.dart:266 | new: Summary / Fertile days |
- [x] Last period card: length and dates, or "None" | now: design/summary_screen.dart:286 | new: Summary / Last period | logs
- [x] Highlights: one card per pattern with a per-day bar chart, "Association only." | now: design/summary_screen.dart:140, 336 | new: Summary / Highlights | logs
- [x] "Your estimates": period estimate, basis and reason; opens cycle report (or Trying) | now: design/summary_screen.dart:312 | new: Summary / Estimate, opens Cycles (or Trying) | prediction
- [x] Basis texts: forecasts paused / waiting for history / broad starting estimate / history plus signals / personal history | now: screens/today_model.dart:245 | new: Summary / Estimate |
- [x] Reason messages: pregnancy, hormonal method, irregular, PCOS, perimenopause, few cycles, not a safe day, BBT shift, positive test | now: domain/engine/prediction_context.dart:107 | new: Summary / Estimate |
- [x] "Read more" card: fertile window, midlife changes, or cycle phases article | now: design/summary_modes.dart:33 | new: Summary / Read more |
- [x] "All articles and assistant" card | now: design/summary_modes.dart:25 | new: Summary / opens Learn |
- [x] Footer "not a medical device … not contraception" | now: design/summary_screen.dart:24 | new: Summary / footer |
- [t] Pregnancy, no dating source: card pointing to Settings | now: design/summary_modes.dart:124 | new: Summary / Pregnancy, opens Pregnancy or You (unclear) | pregnancy dating (test: today_modes_test.dart)
- [x] Pregnancy card: week and day, trimester, 40-week bar, "Based on …", "Log today" | now: design/summary_modes.dart:140 | new: Summary / Pregnancy | pregnancy dating
- [x] Due date card with days left | now: design/summary_modes.dart:163 | new: Summary / Pregnancy |
- [x] "Your daily log" card: count logged today | now: design/summary_modes.dart:112 | new: Summary / Pregnancy | today's log
- [x] "What to expect at N weeks", opens Pregnancy | now: design/summary_modes.dart:178 | new: Summary / Read more |
- [t] Ended pregnancy: "sorry for your loss" (loss only), "updates are off" card (not reachable) | now: design/summary_modes.dart:248 | new: Summary / Ended | no data for this exists (not reachable in the app) (test: modes_test.dart)
- [t] Ended: "Feeling unwell or unsafe?" row (not reachable) | now: design/summary_modes.dart:233 | new: Summary / Ended | (not reachable in the app) (test: modes_test.dart)
- [t] Ended: "Write something down" and "Predictions" rows (not reachable) | now: design/summary_modes.dart:258 | new: Summary / Ended | (not reachable in the app) (test: modes_test.dart)
- [ ] Loading "Loading summary" | now: screens/summary.dart:55 | new: System / Loading | (code only: ui/screens/summary.dart)

## Log (`screens/log.dart`, `design/log_screen.dart`, `design/safety_check.dart`)

- [x] Header: Close, day name, date and cycle day, Save / Saved | now: design/log_screen.dart:353 | new: Log / header |
- [t] "Not saved" notice | now: design/log_screen.dart:287 | new: Log / errors | (test: screens_test.dart)
- [t] "Not saved yet" notice with number limit errors | now: design/log_screen.dart:296 | new: Log / errors | (test: fixes_test.dart)
- [t] Dialog "Not saved … free space" for one-tap changes | now: components/dialogs.dart:176 | new: System / dialog | (test: contraception_test.dart)
- [t] Safety notice with headline, action, reasons, caveat | now: design/safety_check.dart:199 | new: Log / top | safety answers (test: safety_test.dart)
- [t] Safety headlines and actions for each urgency | now: domain/engine/safety.dart:7 | new: keep unchanged | (test: rules_fixture_test.dart)
- [t] Safety reasons (self-harm, heavy bleeding, pregnancy pain, etc.) | now: domain/engine/safety.dart:150 | new: keep unchanged | (test: rules_fixture_test.dart)
- [x] Row "Feeling unwell or unsafe?" with ticked count, opens in place | now: design/safety_check.dart:126 | new: Log / Safety | safetyCheckIn
- [x] Self-harm question first | now: design/safety_check.dart:14 | new: Log / Safety | safetyCheckIn
- [x] 9 safety questions | now: design/safety_check.dart:16 | new: Log / Safety | safetyCheckIn
- [t] 4 pregnancy safety questions | now: design/safety_check.dart:29 | new: Log / Safety | safetyCheckIn (test: safety_test.dart)
- [x] "Answers are only used on this phone" text | now: design/safety_check.dart:162 | new: Log / Safety |
- [t] Safety list opens by itself once per day | now: screens/log.dart:111 | new: Log / Safety | safetyListOpenedFor (test: main_flows_test.dart)
- [x] Flow: light, medium, heavy, clots; tap again to clear | now: design/log_screen.dart:482 | new: Log / Flow | flow
- [ ] "Imported · Apple Health" labels on imported fields | now: design/log_screen.dart:981 | new: Log | healthImports (code only: ui/design/log_screen.dart _imported)
- [x] Symptoms with strength, "All symptoms" / "Fewer" | now: design/log_screen.dart:540 | new: Log / Body | symptoms, symptomRatings
- [t] "How strong" optional detail (plain look only) | now: design/log_screen.dart:599 | new: Log / Body | (not reachable in the app) (test: modes_test.dart)
- [t] "Routine effect" / "Hide effect" per symptom | now: design/log_screen.dart:587 | new: Log / Body | symptomRatings.impairment (test: screens_test.dart)
- [x] "More to log" and search field | now: design/log_screen.dart:311 | new: Log / More |
- [t] Moods, "All moods" / "Fewer" | now: design/log_screen.dart:673 | new: Log / Mood | moods (Mood was hidden on the emulator) (test: screens_test.dart)
- [x] Discharge | now: design/log_screen.dart:418 | new: Log / Discharge | discharge
- [x] Sex & drive | now: design/log_screen.dart:427 | new: Log / Sex and drive | intimacyEvents
- [x] Temperature (BBT °C) | now: design/log_screen.dart:838 | new: Log / Fertility | bbt
- [x] Ovulation test: positive, negative | now: design/log_screen.dart:853 | new: Log / Fertility | opk
- [x] Pregnancy test | now: design/log_screen.dart:854 | new: Log / Fertility | pregnancyTest
- [x] Digestion | now: design/log_screen.dart:440 | new: Log / Digestion | digestion
- [x] Movement | now: design/log_screen.dart:449 | new: Log / Movement | activities
- [x] Daily context | now: design/log_screen.dart:458 | new: Log / Daily context | lifestyle
- [x] Sleep, Contraception, Care & medication groups | now: design/log_screen.dart:806 | new: Log / each group | events
- [x] Weight, water, sleep minutes, steps | now: design/log_screen.dart:911 | new: Log / Measurements | weightKg, waterMl, sleepMinutes, steps
- [x] Notes | now: design/log_screen.dart:962 | new: Log / Notes | notes
- [x] "Check-in coverage": Mark complete | now: design/log_screen.dart:961 | new: Log / Complete | checkInComplete
- [x] Read-only day view (partner): explanation, fields, "Nothing logged for this day.", Close | now: design/log_screen.dart:1066 | new: Log / read only | partnerViewerMode
- [t] Plain look after an ended pregnancy (not reachable) | now: design/log_screen.dart:470 | new: Log | (not reachable in the app) (test: modes_test.dart)
- [ ] Loading "Loading log" | now: screens/log.dart:96 | new: System / Loading | (code only: ui/screens/log.dart)

## Calendar (`screens/calendar.dart`, `design/calendar_screen.dart`)

- [x] Year and month header; tap the title to pick a month | now: design/calendar_screen.dart:99 | new: Calendar |
- [x] Previous and next arrows (60 months back, 24 ahead) | now: design/calendar_screen.dart:110 | new: Calendar |
- [x] Month grid of day petals | now: design/calendar_screen.dart:141 | new: Calendar | logs, prediction
- [t] Year grid of months | now: design/calendar_screen.dart:322 | new: Calendar / month picker | (test: screens_test.dart)
- [x] Legend: Period, Expected, May be fertile | now: design/calendar_screen.dart:356 | new: Calendar |
- [t] "Today" button when in another month | now: design/calendar_screen.dart:188 | new: Calendar | (test: screens_test.dart)
- [x] Day card: date, cycle day, state words | now: design/calendar_screen.dart:227 | new: Calendar / Day |
- [x] Day card: add or remove period button (hidden in partner view) | now: design/calendar_screen.dart:282 | new: Calendar / Day | flow
- [t] Day card: logged symptom and mood tags | now: design/calendar_screen.dart:234 | new: Calendar / Day | symptoms, moods (test: modes_test.dart)
- [x] Day card: "Log this day" / "Edit this day" / "See this day" | now: design/calendar_screen.dart:305 | new: Calendar / Day, opens Log |
- [t] Safety row (ended pregnancy only, not reachable) | now: design/calendar_screen.dart:120 | new: Calendar | (not reachable in the app) (test: modes_test.dart)
- [x] "Fertility estimates must not be used as contraception." | now: design/calendar_screen.dart:127 | new: Calendar / footer |
- [ ] Loading "Loading calendar" | now: screens/calendar.dart:18 | new: System / Loading | (code only: ui/screens/calendar.dart)

## Cycles (`screens/cycles.dart`, `design/cycles_screen.dart`)

- [x] "Last N cycles" / "Your history" header | now: design/cycles_screen.dart:51 | new: Cycles |
- [t] "No completed cycle yet" | now: design/cycles_screen.dart:65 | new: Cycles / empty | period starts (test: cycles_test.dart)
- [x] Cycle length card: 6-cycle average, range, bars by month (not yet tappable) | now: design/cycles_screen.dart:171 | new: Cycles / opens Cycle length | period starts
- [x] History rows of day petals, current and past cycles (no heading tap) | now: design/cycles_screen.dart:338 | new: Cycles / History | logs
- [x] "What repeats": up to 4 patterns, each opens the cycle report | now: design/cycles_screen.dart:116 | new: Cycles / What repeats, opens pattern detail (unclear) | patterns
- [t] "Patterns need at least three entries across two completed cycles" | now: design/cycles_screen.dart:119 | new: Cycles / empty | (test: screens_test.dart)
- [x] "More" row: Cycle report | now: design/cycles_screen.dart:85 | new: remove once the report section below is placed | (removed as planned)
- [x] "More" row: Graphs | now: design/cycles_screen.dart:90 | new: remove once the Graphs section below is placed | (removed as planned)
- [x] "More" row: Doctor summary | now: design/cycles_screen.dart:96 | new: Cycles / For your doctor |
- [t] Ended pregnancy: safety row and "Past bleeding" (not reachable) | now: design/cycles_screen.dart:60, 244 | new: Cycles / Ended | (not reachable in the app) (test: modes_test.dart)
- [ ] Loading "Loading cycles" | now: screens/cycles.dart:19 | new: System / Loading | (code only: ui/screens/cycles.dart)

## Old Graphs page, now `screens/{cycle_length,bleeding,symptoms,temperature,completeness}.dart`

All lines are placed. The old page is deleted. Data is from daily logs.

- [x] Title "Your patterns" and intro | now: screens/graphs.dart:62 | new: Cycles / title only |
- [x] "Create a doctor-ready summary" banner | now: screens/graphs.dart:67, 276 | new: Cycles / For your doctor row |
- [x] Number: Average cycle (6 or 12) | now: screens/graphs.dart:90 | new: Cycle length / big number |
- [x] Number: Recent variation (range in days) | now: screens/graphs.dart:98 | new: Cycle length / beside average |
- [x] Switch 6 / 12 cycles (changes the two numbers and the bars) | now: screens/graphs.dart:576 | new: Cycle length / segmented control | not saved
- [x] Bar chart "One cycle at a time", value per bar, most recent highlighted | now: screens/graphs.dart:137, 616 | new: Cycle length / chart |
- [x] Axis: first date and "Most recent" | now: screens/graphs.dart:138 | new: Cycle length / chart | (now a month name under each petal)
- [x] Trend sentence (more cycles needed / no direction / lengthening or shortening by N days per cycle) | now: screens/graphs.dart:113 | new: Cycle length / under chart |
- [x] Window method note | now: screens/graphs.dart:139, domain/engine/stats.dart:158 | new: Cycle length / How this is counted |
- [t] Empty "Your rhythm will appear here" | now: screens/graphs.dart:132 | new: Cycle length / empty | (now "No completed cycle yet") (test: cycle_length_test.dart)
- [x] Bleeding: "N episodes" | now: screens/graphs.dart:147 | new: Bleeding / header |
- [x] Bleeding: tile per episode (days, start date, drop mark for clots) | now: screens/graphs.dart:745 | new: Bleeding / chart |
- [x] Bleeding method note | now: screens/graphs.dart:155, domain/engine/stats.dart:213 | new: Bleeding / How this is counted |
- [t] Empty "Flow history will appear here" (under 2 episodes) | now: screens/graphs.dart:151 | new: Bleeding / empty | (now "No flow episodes logged yet", only when there are none) (test: cycle_details_test.dart)
- [x] Symptoms: top 6 ranked bars with counts (all time) | now: screens/graphs.dart:180, 804 | new: Symptoms / chart | (now all of them)
- [t] Empty "No patterns yet" | now: screens/graphs.dart:170 | new: Symptoms / empty | (now "Nothing logged yet") (test: cycle_details_test.dart)
- [x] Symptoms by phase: "N complete" check-ins | now: screens/graphs.dart:194 | new: Symptoms by phase / header |
- [x] Symptoms by phase: 5 rows, signal, phase, n/total | now: screens/graphs.dart:207 | new: Symptoms by phase / rows | (now all rows)
- [x] "Unlogged and partial days are excluded … not proof" | now: screens/graphs.dart:212 | new: Symptoms by phase / note |
- [t] Empty "No comparable phase summary yet" | now: screens/graphs.dart:198 | new: Symptoms by phase / empty | (test: cycle_details_test.dart)
- [x] Temperature: latest reading | now: screens/graphs.dart:232 | new: Temperature / big number | bbt
- [x] Temperature: line chart of last 30 readings (within last 60 signal days) | now: screens/graphs.dart:257, graphs_painters.dart:187 | new: Temperature / chart | bbt
- [x] Temperature: first and last dates, spoken range | now: screens/graphs.dart:261, 250 | new: Temperature / chart |
- [x] Number "Positive OPK logs" | now: screens/graphs.dart:939 | new: Ovulation tests / big number (today only shows when 3+ temperatures exist) | opk
- [x] "Observations … does not confirm exact ovulation or pregnancy" | now: screens/graphs.dart:264 | new: Temperature and Ovulation tests / note |
- [t] Empty "Three readings unlock the line" | now: screens/graphs.dart:242 | new: Temperature / empty | (test: cycle_details_test.dart)
- [x] Data completeness · 90 days: percent complete | now: screens/graphs.dart:994 | new: Data completeness / big number | checkInComplete
- [x] Complete check-ins and days with any entry | now: screens/graphs.dart:1005 | new: Data completeness / text |
- [x] Two-layer bar (any entry, complete) | now: screens/graphs.dart:1019 | new: Data completeness / petals |
- [x] Completeness method note | now: screens/graphs.dart:1029, domain/engine/stats.dart:299 | new: Data completeness / How this is counted |
- [ ] Loading "Loading trends" | now: screens/graphs.dart:55 | new: System / Loading | (code only: ui/screens/cycle_details.dart)
- [x] Decorations (rings, leaves, orbit, dashed boxes) | now: screens/graphs_painters.dart:33 | new: remove | (removed as planned)

## Private cycle report, now `screens/{doctor_report,cycle_report_document,repeats,cycle_details}.dart`

- [x] Title and close | now: screens/cycle_report.dart:48 | new: Cycles | (page removed; its content is on Cycles and the detail pages)
- [t] Share button (iPhone only) | now: screens/cycle_report.dart:55 | new: For your doctor / share (unclear) | (now on For your doctor) (test: doctor_report_test.dart)
- [t] Print button in header | now: screens/cycle_report.dart:62 | new: For your doctor / print (unclear) | (now on For your doctor) (test: doctor_report_test.dart)
- [x] "Print or save as PDF" button | now: screens/cycle_report.dart:305 | new: For your doctor (unclear) |
- [t] Errors "report export sheet could not open" / "share sheet could not open" | now: screens/cycle_report_export.dart:15, 20 | new: For your doctor / error | (test: doctor_report_test.dart)
- [ ] "Building your report" | now: screens/cycle_report.dart:71 | new: System / Loading | (code only: ui/screens/doctor_report.dart)
- [t] Safety notice from the last 90 days, with date and headline of each flagged day | now: screens/cycle_report.dart:89 | new: Cycles / top (unclear) | safetyCheckIn (test: cycle_details_test.dart)
- [x] "Generated <date>" and big average days | now: screens/cycle_report.dart:98, 108 | new: Cycle length / big number |
- [x] Contraception context note for the window | now: screens/cycle_report.dart:126, 366 | new: Cycles and Cycle length / note; also in PDF | contraception history
- [x] "N completed cycles" | now: screens/cycle_report.dart:133 | new: Cycle length / header |
- [x] Number: shortest–longest cycle | now: screens/cycle_report.dart:141 | new: Cycle length / range |
- [x] Number: average logged bleeding days | now: screens/cycle_report.dart:145 | new: Bleeding / big number |
- [x] Number: complete check-ins, last 90 | now: screens/cycle_report.dart:149 | new: Data completeness |
- [x] Number: complete-check-in coverage % | now: screens/cycle_report.dart:153 | new: Data completeness |
- [x] Six vs twelve cycles: average, sample size, direction | now: screens/cycle_report.dart:159 | new: Cycle length / 6 and 12 switch |
- [x] "Window stays fixed … not a forecast" note | now: screens/cycle_report.dart:359 | new: Cycle length / How this is counted |
- [x] Cycle rhythm bars (up to 12) and empty "No completed cycle yet" | now: screens/cycle_report.dart:181, 185 | new: Cycle length / chart |
- [x] Bleeding history tiles, days and heaviest flow | now: screens/cycle_report.dart:211 | new: Bleeding / chart |
- [t] Empty "No flow episodes logged yet" and method note | now: screens/cycle_report.dart:206, 212 | new: Bleeding / empty, note | (test: cycle_details_test.dart)
- [x] Patterns: "N found", cards with title, confidence, summary | now: screens/cycle_report.dart:221, 236 | new: Cycles / What repeats (all, not only 4) | patterns
- [t] Pattern card opens "Why this appeared" | now: screens/cycle_report.dart:239, 694 | new: pattern detail (unclear) | (test: cycle_details_test.dart)
- [x] Co-occurrence patterns ("often share a day"), left out of new Cycles | now: domain/engine/patterns.dart:429 | new: Symptoms / logged together |
- [t] Empty "No repeatable pattern yet" | now: screens/cycle_report.dart:227 | new: Cycles / What repeats | (test: cycle_details_test.dart)
- [x] Symptoms by phase rows with number of cycles, empty, note | now: screens/cycle_report.dart:249 | new: Symptoms by phase |
- [x] Most logged: all signals, all time, bars | now: screens/cycle_report.dart:269 | new: Symptoms / Most logged |
- [t] Empty "Symptoms, moods, and events will appear here" | now: screens/cycle_report.dart:275 | new: Symptoms / empty | (test: cycle_details_test.dart)
- [x] Fertility observations: BBT readings, positive OPK logs, note | now: screens/cycle_report.dart:286 | new: Temperature, Ovulation tests |
- [x] Closing method and "bring the original dates" note | now: screens/cycle_report.dart:303, 371 | new: Cycles / How this is counted |
- [t] PDF "Private cycle report": safety, flagged days, contraception, at a glance, six vs twelve, every cycle, bleeding, patterns with explanation, phases, most logged, fertility, methodology | now: screens/cycle_report.dart:376 | new: For your doctor / full report option (unclear) | (now the "Full report" switch) (test: doctor_report_test.dart)
- [ ] PDF page footer "Selenya · page N of M" | now: services/report_pdf.dart:110 | new: keep | (code only: services/report_pdf.dart:110)

## Doctor report (`screens/doctor_report.dart`)

- [x] Title, close, Share (iPhone), Print | now: screens/doctor_report.dart:65 | new: For your doctor / header and main button |
- [t] Export error | now: screens/doctor_report.dart:101 | new: For your doctor / error | (test: doctor_report_test.dart)
- [x] "Cycle summary", generated date, age, "from self-reported data", covered range | now: screens/doctor_report.dart:107, 250 | new: For your doctor / preview | birthYear
- [t] Range choice: 30 days, 3, 6 (default), 12 months, All time, Custom | now: screens/doctor_report.dart:282, domain/date_range.dart:24 | new: For your doctor / dates | not saved (test: doctor_report_test.dart)
- [t] Custom From and To date pickers | now: screens/doctor_report.dart:304 | new: For your doctor / dates | (test: doctor_report_test.dart)
- [x] "N logged days of M · outside not included · tracking began" | now: screens/doctor_report.dart:324 | new: For your doctor / dates |
- [x] Switch: Mood and mental-health entries (off) | now: screens/doctor_report.dart:129 | new: For your doctor / include | not saved
- [x] Switch: Sexual and intimacy entries (off) | now: screens/doctor_report.dart:135 | new: For your doctor / include | not saved
- [x] Switch: Pregnancy and ovulation test entries (off) | now: screens/doctor_report.dart:140 | new: For your doctor / include | not saved
- [x] Rows: range, entries, complete check-ins, any-entry days | now: screens/doctor_report.dart:172 | new: For your doctor / preview |
- [x] Row: current contraception context | now: screens/doctor_report.dart:190, 361 | new: For your doctor / preview | contraception history or profile
- [x] Rows: periods logged, 6 and 12 cycle average, average bleeding | now: screens/doctor_report.dart:192 | new: For your doctor / preview |
- [x] Row: cycle regularity (or "Not enough data") | now: screens/doctor_report.dart:200 | new: For your doctor / preview |
- [x] Row: next period estimate (or "Paused for current context") | now: screens/doctor_report.dart:207 | new: For your doctor / preview | cycleLength
- [x] Most-reported symptoms (8), "None logged." | now: screens/doctor_report.dart:215 | new: For your doctor / preview |
- [x] Symptom-phase summary, "Not enough complete check-ins" | now: screens/doctor_report.dart:221 | new: For your doctor / preview |
- [t] Included mood, intimacy and test counts | now: screens/doctor_report.dart:233 | new: For your doctor / preview | (test: doctor_report_test.dart)
- [x] Methodology and limits | now: screens/doctor_report.dart:336 | new: For your doctor / preview |
- [x] Disclaimer | now: screens/doctor_report.dart:348 | new: For your doctor / preview |
- [t] Printed PDF of the same, black on white | now: screens/doctor_report.dart:255 | new: For your doctor / Share as PDF | (test: doctor_report_test.dart)

## Learn (`screens/learn.dart`, `screens/article.dart`)

Overlap: none of the statistics are here. It only repeats the assistant entry (also in Settings) and the article links on Summary.

- [x] Title "Read, ask, notice" and intro | now: screens/insights.dart:89 | new: Learn / title only |
- [x] Assistant banner | now: screens/insights.dart:206 | new: Learn / Assistant row (suggest only when a key is set) | vault: AI keys
- [x] Search field and clear button | now: screens/insights.dart:388, 402 | new: Learn / Search |
- [x] Category chips that jump to a section | now: screens/insights.dart:449 | new: Learn / Topics |
- [t] Sections per category with count; your goal's one first, "Chosen for your focus" | now: screens/insights.dart:137 | new: Learn / featured and Topics | goal (test: insights_test.dart)
- [t] 8 article cards: title, minutes | now: screens/insights.dart:648, domain/content/articles.dart:30 | new: Learn / topic list | (test: insights_test.dart)
- [t] "◆ Saved" mark on saved articles | now: screens/insights.dart:711 | new: Learn / topic list | bookmarks (test: insights_test.dart)
- [t] "Results for …" / "Nothing matched yet" | now: screens/insights.dart:170 | new: Learn / Search | (test: insights_test.dart)
- [t] "Try a broader word, or ask Selenya AI" | now: screens/insights.dart:187 | new: Learn / empty | (test: insights_test.dart)
- [x] Article: category, title, minutes, text | now: screens/article.dart:31 | new: Article | slug
- [x] Article: save star | now: screens/article.dart:92 | new: Article / Save | bookmarks
- [x] "Educational content only, not medical advice" | now: screens/article.dart:60 | new: Article / footer |
- [t] Unknown article shows an empty page | now: screens/article.dart:20 | new: Article | (now "Article not found") (test: insights_test.dart)

## Settings, now You and its pages (`screens/{you,settings_actions,pregnancy_dates,privacy,backup,partner_sharing,apple_health,app_icon,appearance,about}.dart`)

- [x] Title "Settings" and status message card after actions | now: screens/settings.dart:394, 396 | new: You; each page shows its own result |
- [ ] Loading "Loading settings" | now: screens/settings.dart:384 | new: System / Loading | (code only: ui/screens/you.dart:49)
- [t] Partner view refusal "can only be read here" | now: screens/settings.dart:137, app/providers.dart:149 | new: You / notice | (test: you_test.dart)

Goal and pregnancy date
- [x] Goal: Cycle tracking, Trying to conceive, Pregnancy, Perimenopause | now: screens/settings.dart:538 | new: You / goal | goal, profile.primaryGoal
- [t] Goal result messages and failure | now: screens/settings_actions.dart:74 | new: You / goal | (test: you_test.dart)
- [t] Dating source dropdown (pregnancy goal) | now: screens/settings.dart:451 | new: Pregnancy / Dates (unclear) | profile.reproductive.pregnancyDating (test: pregnancy_test.dart)
- [t] Dating date picker with clear | now: screens/settings.dart:636 | new: Pregnancy / Dates | pregnancyLMP (test: pregnancy_test.dart)
- [t] "Current dating status": Provisional / Clinician assigned | now: screens/settings.dart:646 | new: Pregnancy / Dates | (test: pregnancy_test.dart)
- [t] "Update pregnancy timeline" Save, with results (cleared / provisional / clinician) | now: screens/settings.dart:654, settings_actions.dart:90 | new: Pregnancy / Dates | (test: pregnancy_test.dart)
- [x] "Pregnancy week & checklist" row, or "add dating source first" | now: screens/settings.dart:670 | new: You / Pregnancy row (unclear) |

Personalize
- [x] "Customize daily trackers" | now: screens/settings.dart:579 | new: You / What you log |
- [x] "Cycle report & patterns" | now: screens/settings.dart:584 | new: Cycles tab |
- [x] "Contraception & medication history" | now: screens/settings.dart:589 | new: You / Medicine |
- [x] "App icon" row (only if the phone supports it) | now: screens/settings.dart:595 | new: You / App icon |
- [x] "TTC daily guide" (trying goal) | now: screens/settings.dart:601 | new: You / Trying to conceive |
- [x] "Perimenopause timeline" (peri goal) | now: screens/settings.dart:607 | new: You / Perimenopause |
- [x] App icon dialog: icons with pictures, Cancel | now: screens/settings.dart:866 | new: App icon |
- [x] App icon warning (iPhone / Android) | now: screens/settings.dart:874 | new: App icon |
- [t] "App icon changed to …" / could not be changed | now: screens/settings.dart:189 | new: App icon | phone setting (test: app_icon_test.dart)

Privacy & lock
- [x] Note about app switcher and Android screenshots | now: screens/settings.dart:410 | new: Privacy and lock / status |
- [x] PIN lock on/off row | now: screens/settings.dart:414 | new: Privacy and lock / PIN switch | pinHash, pinSalt
- [t] Dialog "Choose a 4-digit PIN" (forgotten PIN cannot be recovered), Set PIN, Cancel | now: screens/settings.dart:147 | new: Privacy and lock / set PIN | (test: privacy_test.dart)
- [t] "PIN must be 4 digits." / enabled / removed / failed | now: screens/settings_actions.dart:115 | new: Privacy and lock | (test: privacy_test.dart)
- [x] Biometric unlock row: On, Available, Unavailable, Checking | now: screens/settings.dart:419 | new: Privacy and lock / Face ID or fingerprint switch | biometricLock
- [t] "Set a PIN first", "No enrolled biometric", "cancelled", on/off messages | now: screens/settings.dart:163 | new: Privacy and lock | (test: privacy_test.dart)
- [t] Biometric prompt "Confirm biometric unlock for Selenya" | now: screens/settings.dart:173 | new: Privacy and lock | (test: privacy_test.dart)
- [t] "Secret storage" status row | now: screens/settings.dart:433 | new: Privacy and lock, only when something is wrong | (test: privacy_test.dart)

Device
- [x] "Import period history from Apple Health" (iPhone; shows Unavailable) | now: screens/settings.dart:687 | new: You / Apple Health | health-import consent (iPhone page; import not run)
- [x] "Import other Apple Health data" (iPhone; shows Unavailable) | now: screens/settings.dart:696 | new: Apple Health | (iPhone page; import not run)
- [ ] Import result and failure messages (not reachable) | now: screens/settings.dart:334, 366 | new: Apple Health | (not reachable: ui/screens/apple_health.dart)
- [x] "Clear imported health data" (both platforms), results | now: screens/settings.dart:719, 376 | new: Apple Health; Android needs a home (unclear) | healthImports
- [ ] "Kept your entry over the import" list (not reachable) | now: screens/settings.dart:747 | new: Apple Health | (not reachable: ui/screens/apple_health.dart)
- [x] Import privacy note (iPhone) | now: screens/settings.dart:725 | new: Apple Health |
- [x] Home-screen widget status row | now: screens/settings.dart:710 | new: Help and about / status (unclear) |

Data and backup
- [x] "Export a backup file" (not encrypted), result, share sheet | now: screens/settings.dart:328, 197 | new: Backup and export |
- [x] "Export encrypted" | now: screens/settings.dart:332 | new: Backup and export |
- [t] Dialog "Choose a passphrase" (cannot be recovered) | now: screens/settings.dart:206 | new: Backup and export | (test: settings_pages_test.dart)
- [x] "Import from file" (file picker), "Imported N days", "Import failed." | now: screens/settings.dart:453, 221 | new: Backup and export |
- [t] Dialog "Passphrase for this file" | now: screens/settings.dart:230 | new: Backup and export | (test: main_flows_test.dart)
- [x] "Restore from cloud backup" | now: screens/settings.dart:455 | new: Backup and export |
- [t] Dialog "Backup server address" | now: screens/settings.dart:242 | new: Backup and export | backupEndpoint (test: settings_pages_test.dart)
- [ ] Dialog "Recovery code" | now: screens/settings.dart:250 | new: Backup and export | recoveryCode (code only: ui/screens/backup.dart:87)
- [t] Restore errors: no backup found, failed (code), unexpected reply, wrong passphrase, not an export file | now: data/relay.dart:60, data/transfer.dart:67, data/crypto.dart:71 | new: Backup and export / errors | (test: transfer_test.dart)

Partner, old records, delete
- [x] "Partner sharing is not available in this version" text and row | now: screens/settings.dart:464, 469 | new: You / Partner sharing |
- [t] "Delete the shared copy" (only if shared), results | now: screens/settings.dart:475, 264 | new: Partner sharing | partnerShareCode, backupEndpoint (test: settings_pages_test.dart)
- [x] "Records left behind" card with list (only after a partial move) | now: screens/settings.dart:505 | new: Backup and export / Unreadable records (unclear) | legacyUnreadable
- [x] "Try to read them again" and its results | now: screens/settings.dart:512 | new: same | legacyUnreadable
- [x] "Delete all data" | now: screens/settings.dart:487 | new: Privacy and lock / Delete all data |
- [t] Confirm dialog "Delete all data?" (also server copies) | now: screens/settings.dart:270 | new: Privacy and lock | all data, reminders, widget (test: privacy_test.dart)
- [t] Dialog "Your data was deleted here only" | now: screens/settings.dart:287, settings_actions.dart:155 | new: Privacy and lock | (test: privacy_test.dart)
- [ ] "Your data could not be deleted." | now: screens/settings.dart:294 | new: Privacy and lock | (code only: ui/screens/privacy.dart:103)

Assistant
- [x] "Open Selenya AI" row with provider state | now: screens/settings.dart:772 | new: You / Assistant | aiProvider, vault
- [t] "Remove saved credential" row and messages | now: screens/settings.dart:786, 303 | new: Assistant / settings | vault: AI key, aiKey (test: assistant_test.dart)

About
- [x] "Selenya exists because …" text | now: screens/settings.dart:803 | new: Help and about |
- [x] Privacy policy link | now: screens/settings.dart:808 | new: Help and about; also Privacy and lock |
- [x] Source code link (AGPL-3.0) | now: screens/settings.dart:809 | new: Help and about |
- [x] "Open-source licences" (licence page) | now: screens/settings.dart:811 | new: Help and about |
- [x] "Contact & links" open/close | now: screens/settings.dart:821 | new: Help and about / Contact |
- [ ] Email link | now: screens/settings.dart:827 | new: Help and about | (code only: ui/screens/about.dart, sheet not opened)
- [ ] Website link | now: screens/settings.dart:831 | new: Help and about | (code only: ui/screens/about.dart, sheet not opened)
- [ ] GitHub link | now: screens/settings.dart:833 | new: Help and about | (code only: ui/screens/about.dart, sheet not opened)
- [ ] LinkedIn link | now: screens/settings.dart:838 | new: Help and about | (code only: ui/screens/about.dart, sheet not opened)
- [ ] Instagram link | now: screens/settings.dart:843 | new: Help and about | (code only: ui/screens/about.dart, sheet not opened)
- [t] Ko-fi link | now: screens/settings.dart:847 | new: Help and about | (test: settings_pages_test.dart)
- [x] Footer: open source, based on Lunara, not affiliated with Flo, not a medical device, removing the app deletes history | now: screens/settings.dart:491 | new: Help and about (keep the Lunara line) |

## Reminders (`screens/reminders.dart`)

- [x] Heading with state: Saving, Unavailable, Blocked, Ready, Off; "N active" | now: screens/reminder_settings.dart:87, 220 | new: Reminders / header | permissions.notifications
- [x] "No account or server is used" / "cannot be delivered yet" text | now: screens/reminder_settings.dart:225 | new: Reminders |
- [x] Switch "Private previews" with both explanations | now: screens/reminder_settings.dart:103 | new: Reminders; also status in Privacy and lock | reminder settings blob
- [x] Switch "Quiet hours" | now: screens/reminder_settings.dart:119 | new: Reminders / Quiet hours |
- [t] Quiet hours From and Until time pickers | now: screens/reminder_settings.dart:246 | new: Reminders / Quiet hours | (test: settings_pages_test.dart)
- [x] Reminder: Cycle check-in (switch, time) | now: screens/reminder_settings.dart:134, domain/engine/reminder_preferences.dart:50 | new: Reminders / row |
- [x] Reminder: Contraception routine | now: domain/engine/reminder_preferences.dart:61 | new: Reminders; also Medicine |
- [x] Reminder: Medication | now: domain/engine/reminder_preferences.dart:72 | new: Reminders; also Medicine |
- [x] Reminder: Basal temperature | now: domain/engine/reminder_preferences.dart:83 | new: Reminders |
- [x] Reminder: Ovulation test | now: domain/engine/reminder_preferences.dart:94 | new: Reminders |
- [x] Reminder: Pregnancy week (weekly) | now: domain/engine/reminder_preferences.dart:105 | new: Reminders |
- [x] Reminder: Lifestyle check-in | now: domain/engine/reminder_preferences.dart:116 | new: Reminders |
- [t] Time picker for each reminder (off when the reminder is off) | now: screens/reminder_settings.dart:340 | new: Reminders | (test: settings_pages_test.dart)
- [x] "A notification never confirms fertility, pregnancy …" | now: screens/reminder_settings.dart:139 | new: Reminders / footer |
- [t] Result messages: saved not delivered, all off, blocked, updated, could not update | now: screens/settings_actions.dart:212, reminder_settings.dart:44 | new: Reminders | reminderEmail, reminderTime removed on save (test: settings_actions_test.dart)
- [t] Phone permission request when a reminder is turned on | now: screens/reminder_settings.dart:366 | new: Reminders | notifications consent (test: settings_actions_test.dart)
- [t] Notification texts (private and by kind) | now: domain/engine/reminders.dart:466 | new: keep | (test: rules_fixture_test.dart)
- [t] Notification actions "Done" and "Snooze 15 min" | now: services/notifications.dart:29, 62 | new: keep | reminder settings blob (test: reminder_actions_test.dart)
- [ ] Tapping a pregnancy reminder opens the pregnancy guide | now: app/reminders.dart:76 | new: Pregnancy | (code only: app/reminders.dart:76)

## Home-screen widget (Android)

- [ ] Cycle widget: day / period / ovulation headline and next-period detail | now: domain/widget_snapshot.dart:84 | new: keep | prediction widget not looked at; (code only: domain/widget_snapshot.dart)
- [ ] Pregnancy widget: week and days to due date | now: domain/widget_snapshot.dart:57 | new: keep | pregnancy dating widget not looked at; (code only: domain/widget_snapshot.dart)

## What you log (`screens/trackers.dart`)

- [x] Title, close without saving, intro | now: screens/trackers.dart:88 | new: What you log |
- [x] "N visible" | now: screens/trackers.dart:105 | new: What you log / header |
- [x] Section rows with description and item count (14 sections) | now: screens/trackers.dart:180, domain/content/tracker_catalog.dart:31 | new: What you log / rows | tracker customization
- [t] Move up and move down | now: screens/trackers.dart:195 | new: What you log | tracker customization (test: trackers_test.dart)
- [t] Show/hide switch (at least one stays on) | now: screens/trackers.dart:201 | new: What you log | tracker customization (test: trackers_test.dart)
- [x] "Hiding … keeps all entries" note | now: screens/trackers.dart:128 | new: What you log |
- [t] "Save tracker layout" (dialog if it fails) | now: screens/trackers.dart:134 | new: What you log | (test: trackers_test.dart)
- [x] "Restore default order" | now: screens/trackers.dart:136 | new: What you log |
- [t] Partner read-only note | now: screens/trackers.dart:132 | new: What you log | (test: trackers_test.dart)

## Medicine (`screens/medicine.dart`)

- [x] Title, close, intro "Track what you're on" | now: screens/contraception.dart:128 | new: Medicine |
- [x] Current list, "N active", "No active regimen recorded." | now: screens/contraception.dart:144 | new: Medicine / main card | contraception regimens
- [x] Row: method, product, since, next renewal, notes | now: screens/contraception.dart:150 | new: Medicine |
- [t] "End" button | now: screens/contraception.dart:164 | new: Medicine / entry | endDate (test: contraception_test.dart)
- [t] "Delete" button | now: screens/contraception.dart:122 | new: Medicine / entry | (test: contraception_test.dart)
- [t] Confirm "Delete this entry?" | now: screens/contraception.dart:98 | new: Medicine / dialog | (test: contraception_test.dart)
- [t] Add form: method dropdown | now: screens/contraception.dart:223 | new: Medicine / Add (+) | regimen.method (test: contraception_test.dart)
- [t] Add form: product name | now: screens/contraception.dart:241 | new: Medicine / Add | productName (test: contraception_test.dart)
- [t] Add form: start date | now: screens/contraception.dart:251 | new: Medicine / Add | startDate (test: contraception_test.dart)
- [t] Add form: renewal interval days | now: screens/contraception.dart:258 | new: Medicine / Add | renewalIntervalDays, nextRenewalDate (test: contraception_test.dart)
- [t] Add form: notes | now: screens/contraception.dart:274 | new: Medicine / Add | notes (test: contraception_test.dart)
- [t] "Add regimen" button, errors "Add a start date." and interval limit | now: screens/contraception.dart:188, 66 | new: Medicine / Add | (test: contraception_test.dart)
- [t] Past list with dates and Delete | now: screens/contraception.dart:194 | new: Medicine / Before | (test: contraception_test.dart)
- [t] Partner read-only note | now: screens/contraception.dart:178 | new: Medicine | (test: contraception_test.dart)
- [x] "Stored locally, encrypted …" note | now: screens/contraception.dart:209 | new: Medicine / footer |

## Trying to conceive (`screens/ttc.dart`)

- [x] Title, close, "Reading your cycle" | now: screens/ttc.dart:24 | new: Trying to conceive |
- [x] Today: date, day label (More data needed / Outside / Higher-fertility / Within) and reason | now: screens/ttc.dart:62, domain/engine/ttc.dart:153 | new: Trying to conceive / subtitle |
- [x] 7-day window strip with today and ovulation | now: screens/ttc.dart:81 | new: Trying to conceive / Likely fertile days |
- [x] "Estimated ovulation … ±N days" | now: screens/ttc.dart:92 | new: same |
- [t] Empty "More cycle history needed" | now: screens/ttc.dart:99 | new: same / empty | (test: ttc_test.dart)
- [x] Number: days with sex in window | now: screens/ttc.dart:108 | new: Trying to conceive / card | intimacyEvents
- [x] Number: prenatal vitamin days of 14 | now: screens/ttc.dart:112 | new: Prenatal vitamin | events
- [x] Number: temperature readings, 30 days | now: screens/ttc.dart:114 | new: Temperature | bbt
- [x] Number: ovulation tests this cycle | now: screens/ttc.dart:115 | new: Ovulation tests | opk
- [x] Temperature status, explanation, latest shift date | now: screens/ttc.dart:121 | new: Temperature |
- [x] Ovulation test explanation and last positive | now: screens/ttc.dart:127 | new: Ovulation tests |
- [x] Pregnancy-test timing: marker date, message, expected period | now: screens/ttc.dart:133, domain/engine/ttc.dart:201 | new: When to take a pregnancy test |
- [t] 6 guide cards, each opens, with "Read source" link | now: screens/ttc.dart:145, domain/content/ttc_guide.dart:30 | new: Trying to conceive / Learn rows | (test: ttc_test.dart)
- [t] 4 source links | now: screens/ttc.dart:162, domain/content/ttc_guide.dart:68 | new: Trying to conceive / Sources | (test: ttc_test.dart)
- [x] Notes and "not contraception" | now: screens/ttc.dart:168 | new: Trying to conceive / footer |

## Pregnancy (`screens/pregnancy.dart`)

- [t] "Check the pregnancy date" (missing or out of window) | now: screens/pregnancy.dart:87 | new: Pregnancy / empty | (test: pregnancy_test.dart)
- [t] Safety notice | now: screens/pregnancy.dart:115 | new: Pregnancy / top | today's safety answers (test: pregnancy_test.dart)
- [x] Trimester, "N weeks, N days." | now: screens/pregnancy.dart:139 | new: Pregnancy / ring centre |
- [x] Due date (estimated or not) and days left | now: screens/pregnancy.dart:144 | new: Pregnancy / ring |
- [x] Dating source and "Provisional until reviewed" / "Clinician assigned" | now: screens/pregnancy.dart:151 | new: Pregnancy / under ring |
- [x] Progress bar of 280 days | now: screens/pregnancy.dart:155 | new: Pregnancy / 40-week ring |
- [x] Tabs: This week, Checklist, Questions | now: screens/pregnancy.dart:41 | new: Pregnancy / segmented control |
- [x] Previous and next week (0 to 42) | now: screens/pregnancy.dart:174 | new: Pregnancy / week |
- [t] "Return to your current week" | now: screens/pregnancy.dart:201 | new: Pregnancy / week | (test: pregnancy_test.dart)
- [x] Week: title, development | now: screens/pregnancy.dart:214 | new: Pregnancy / Your baby |
- [x] Week: your body, overview | now: screens/pregnancy.dart:221 | new: Pregnancy / You |
- [x] Week: "One useful focus", care team comes first | now: screens/pregnancy.dart:228 | new: Pregnancy / This week |
- [x] Urgent-care warning on every week | now: screens/pregnancy.dart:240 | new: Pregnancy / keep word for word |
- [t] Checklist: "N% complete", bar, intro | now: screens/pregnancy.dart:260 | new: Pregnancy / To do | (test: pregnancy_test.dart)
- [t] 4 checklist groups with tick rows and detail | now: screens/pregnancy.dart:278, domain/content/pregnancy_guide.dart:251 | new: Pregnancy / To do | pregnancyChecklistCompleted (test: pregnancy_test.dart)
- [t] Partner read-only checklist | now: screens/pregnancy.dart:257 | new: Pregnancy / To do | (test: pregnancy_test.dart)
- [t] 8 questions with answers and "Read source" | now: screens/pregnancy.dart:302, domain/content/pregnancy_guide.dart:364 | new: Pregnancy / To ask | (test: pregnancy_test.dart)
- [t] Source links | now: screens/pregnancy.dart:321 | new: Pregnancy / Sources | (test: pregnancy_test.dart)
- [x] Footer: dating reference, "not prenatal care" | now: screens/pregnancy.dart:127 | new: Pregnancy / footer |

## Perimenopause (`screens/perimenopause.dart`)

- [x] Title, close, "Reading your private log" | now: screens/perimenopause.dart:26 | new: Perimenopause |
- [x] Hero text, "Private on-device summary", "Not a diagnosis" | now: screens/perimenopause.dart:237 | new: Perimenopause / subtitle and footer |
- [x] Snapshot heading (first check-in / no symptoms / pattern ready) | now: screens/perimenopause.dart:341 | new: Perimenopause / main card |
- [x] Score out of 100 | now: screens/perimenopause.dart:366 | new: Perimenopause / main card | logs
- [t] Logged days and coverage % | now: screens/perimenopause.dart:388 | new: same | (test: perimenopause_test.dart)
- [x] Trend line (more / less / similar / log 5+ days) | now: screens/perimenopause.dart:192 | new: same |
- [x] "Start a check-in" / "Update today's check-in" (opens Log) | now: screens/perimenopause.dart:421 | new: Perimenopause / button |
- [t] Recent symptoms, 28 days, days and latest date (the "›" rows do nothing) | now: screens/perimenopause.dart:61 | new: Perimenopause / What you felt most | (test: perimenopause_test.dart)
- [x] Empty "No tracked midlife symptoms" | now: screens/perimenopause.dart:55 | new: same / empty |
- [t] Symptom domains: share of logged days | now: screens/perimenopause.dart:81 | new: Perimenopause / domains (unclear) | (test: perimenopause_test.dart)
- [x] Six 28-day windows chart | now: screens/perimenopause.dart:90 | new: Perimenopause / Days with symptoms |
- [x] Cycle observations, with "worth discussing" dot | now: screens/perimenopause.dart:114, domain/engine/perimenopause.dart:264 | new: Perimenopause / Your cycles |
- [t] Empty "No strong cycle marker yet" | now: screens/perimenopause.dart:107 | new: same | (test: perimenopause_test.dart)
- [t] Relief notebook: 6 topic chips | now: screens/perimenopause.dart:614, domain/content/perimenopause_relief.dart:41 | new: What can help | (test: perimenopause_test.dart)
- [t] Topic card: intro, things to try | now: screens/perimenopause.dart:649 | new: What can help | (test: perimenopause_test.dart)
- [t] "Questions for a clinician" (opens) | now: screens/perimenopause.dart:657 | new: To ask your doctor | (test: perimenopause_test.dart)
- [t] "Read public-health guidance" link | now: screens/perimenopause.dart:663 | new: What can help | (test: perimenopause_test.dart)
- [t] Source links | now: screens/perimenopause.dart:137 | new: Perimenopause / Sources | (test: perimenopause_test.dart)
- [x] Method note | now: screens/perimenopause.dart:142 | new: Perimenopause / footer |

## Assistant (`screens/assistant.dart`)

- [x] Header: close, "Selenya AI", settings button | now: screens/assistant.dart:414, 439 | new: Assistant |
- [ ] "Preparing your private space…" | now: screens/assistant.dart:381 | new: System / Loading | (code only: ui/screens/assistant.dart:323)
- [t] Setup: provider cards Anthropic, OpenAI, OpenRouter | now: screens/assistant.dart:512 | new: Assistant / settings | aiProvider (test: assistant_test.dart)
- [t] API key field ("Saved securely, enter to replace") | now: screens/assistant.dart:604 | new: Assistant / settings | vault: AI keys (test: assistant_test.dart)
- [t] Key help text (Anthropic, OpenRouter) | now: screens/assistant.dart:619 | new: Assistant / settings | (test: assistant_test.dart)
- [t] Model dropdown or text field | now: screens/assistant.dart:628 | new: Assistant / settings | aiModel (test: assistant_test.dart)
- [ ] "Storage: …" text | now: screens/assistant.dart:653 | new: Assistant; hide technical words | (code only: ui/screens/assistant.dart:717, now plain words)
- [t] "Remove saved credential" | now: screens/assistant.dart:664 | new: Assistant / settings | (test: assistant_test.dart)
- [t] "Save connection" | now: screens/assistant.dart:518 | new: Assistant / settings | aiProvider, aiModel (test: assistant_test.dart)
- [t] Messages: wrong key, missing key, subscription token, saved, removed, load/save errors | now: screens/assistant.dart:43, 183, 254 | new: Assistant / errors | (test: assistant_test.dart)
- [t] Old stored OpenAI key is moved to secure storage on open | now: screens/assistant.dart:156 | new: keep | aiKey (test: assistant_test.dart)
- [t] "Tracker context" panel with "Nothing shared / N selected" | now: screens/assistant.dart:720 | new: Assistant / What to share | (test: assistant_test.dart)
- [t] Share switch: Cycle summary | now: screens/assistant.dart:79 | new: same | aiConsent (test: assistant_test.dart)
- [ ] Share switch: Symptoms & mood | now: screens/assistant.dart:84 | new: same | aiConsent (switch not tapped in a test; code: ui/screens/assistant.dart)
- [ ] Share switch: Fertility & intimacy (sensitive) | now: screens/assistant.dart:89 | new: same | aiConsent (switch not tapped in a test; code: ui/screens/assistant.dart)
- [t] Share switch: Private notes (sensitive) | now: screens/assistant.dart:94 | new: same | aiConsent (test: assistant_test.dart)
- [t] Empty chat: heading and text | now: screens/assistant.dart:995 | new: Assistant / empty | (test: assistant_test.dart)
- [t] 3 starter questions | now: screens/assistant.dart:100 | new: Assistant / empty | (test: assistant_test.dart)
- [t] Message bubbles (selectable), "Thinking…" | now: screens/assistant.dart:1145, 1184 | new: Assistant / chat | not stored (test: assistant_test.dart)
- [t] Urgent reply made on the phone, "no provider request was made" | now: screens/assistant.dart:318, 327 | new: Assistant / keep unchanged | (test: assistant_test.dart)
- [t] Provider errors, "Something went wrong." | now: screens/assistant.dart:334, data/assistant_client.dart:200 | new: Assistant / errors | (test: assistant_test.dart)
- [t] Message field and send button | now: screens/assistant.dart:1241, 1257 | new: Assistant | (test: assistant_test.dart)
- [x] "Educational support only · not diagnosis or emergency care" | now: screens/assistant.dart:1282 | new: Assistant / footer |

## Shared dialogs and pickers (`components/dialogs.dart`, `components/safety_banner.dart`, `design/`)

- [t] Confirm dialog (Cancel, action) | now: components/dialogs.dart:10 | new: shared parts | (test: privacy_test.dart)
- [t] Message dialog (OK) | now: components/dialogs.dart:45 | new: shared parts | (test: contraception_test.dart)
- [t] Text/PIN/passphrase prompt dialog (Cancel, action) | now: components/dialogs.dart:65 | new: shared parts | (test: privacy_test.dart)
- [t] Date picker row with "Choose a date / month" and clear | now: screens/onboarding.dart:2293 | new: shared parts | (test: contraception_test.dart)
- [x] Bottom sheet with title and close (not used by any screen) | now: components/app_sheet.dart:8 | new: delete | (removed: app_sheet.dart is gone)
- [t] Safety banner | now: components/safety_banner.dart:9 | new: replace with SafetyNotice | (SafetyBanner kept and restyled; Cycles uses it) (test: components_test.dart)
- [t] Source link and "Read source" link | now: components/health.dart:708, 794 | new: shared parts | (test: ttc_test.dart)
- [x] Plus/minus open sections | now: components/health.dart:726 | new: replace with rows | (replaced with rows)

## Routes and taps in the new structure

From `app/router.dart`. Taps are counted from any tab. "You" is one tap from Summary (two from Calendar or Cycles, via Summary).

| Route | How it is reached now | Taps |
|---|---|---|
| `/today` | tab | Summary tab, 0 |
| `/calendar` | tab | Calendar tab, 0 |
| `/cycles` | tab | Cycles tab, 0 |
| `/welcome` | first run, after delete all | automatic |
| `/you` | Summary settings button; pregnancy cards | Summary > You, 1 |
| `/insights` (Learn) | Summary "All articles and assistant"; You | Summary > Learn, 1; You > Learn, 2 |
| `/article/:slug` | Summary "Read more"; Learn | Summary card, 1; Learn > featured article, 2 |
| `/assistant` | You; Learn | 2 |
| `/appearance`, `/app-icon` | You | You > page, 2 |
| `/settings/:part` (reminders, backup, partner, health, about) | You; reminders also from Privacy and Medicine; backup also from Privacy and Partner | You > page, 2 |
| `/privacy` | You "Private to you" | 2 |
| `/unreadable-records` | notice on You; Backup and export (only when records were left) | You > notice, 2 |
| `/cycle-length` | Cycles; Summary estimate | 1 |
| `/bleeding`, `/symptoms`, `/symptoms-by-phase`, `/temperature`, `/ovulation-tests`, `/completeness`, `/repeats` | Cycles | Cycles > page, 1 |
| `/doctor-report` | Cycles "Doctor summary"; You "For your doctor" | 1 or 2 |
| `/trackers` | You "What you log" | 2 |
| `/contraception` | You "Medicine" | 2 |
| `/ttc` | Summary card; estimate card; You (trying goal) | Summary card, 1; You > Trying, 2 |
| `/pregnancy` | Summary "What to expect"; You (pregnancy goal); reminder tap | 1 or 2 |
| `/perimenopause` | Summary card; You (peri goal) | 1 or 2 |
| Log (not a route) | tab bar, Summary, Calendar, Perimenopause, Trying, safety rows | 1 from any tab |

The old `/settings`, `/graphs` and `/cycle-report` routes are gone.

Watch: from Calendar, any You page is Summary (1) > You (2) > page (3). A control inside that page is a fourth tap, which is fine only if the page itself counts as the feature.

## Wording to fix

Internal or raw values shown to users
- [ ] ISO date on the Android widget: "Next period estimate · 2027-01-09" | domain/widget_snapshot.dart:95 | still: domain/widget_snapshot.dart:95
- [ ] "insufficient-data", "lengthening" style ids for direction, screen and PDF | screens/cycle_report.dart:168, 414; domain/engine/stats.dart:54 | screen fixed; PDF still: ui/screens/cycle_report_document.dart:119
- [x] "somewhat-irregular (range 9d)" in the doctor report | screens/doctor_report.dart:203
- [x] "Session memory", and storage ids with "hardware protected" | screens/settings.dart:56 | (app/device_facts.dart:31 still builds the text, nothing shows it)
- [x] "memory only until the app closes" / storage ids | screens/assistant.dart:169, 653
- [ ] Error type name or raw error on the startup screen | components/startup_error.dart:138 | still: ui/components/startup_error.dart:92-96
- [t] Raw stored ids in read-only day view (flow, discharge, tests) | design/log_screen.dart:1085 | (fixed; test: modes_test.dart)
- [ ] Raw flow id "heaviest flow clots" | screens/cycle_report.dart:433, 537 | still: ui/screens/bleeding.dart:73, 88; cycle_report_document.dart:138
- [ ] Raw phase and confidence names in lower case | screens/cycle_report.dart:444, 452; screens/doctor_report.dart:229 | doctor page fixed; PDF still: cycle_report_document.dart:149, 157
- [x] "OPK: positive" rows | screens/doctor_report.dart:486
- [x] Bare day digits cut from the ISO date, and month names not in the phone's language | screens/ttc.dart:213, 218
- [ ] English-only month names and US order in the report range | domain/date_range.dart:96 (comment says this is on purpose for doctors; unclear) | kept on purpose for doctors: domain/date_range.dart:89-115

OPK and BBT
- [x] "Positive OPK logs", "BBT and OPK are plotted" | screens/graphs.dart:264, 939
- [ ] "BBT readings", "positive OPK logs" | screens/cycle_report.dart:293, 297, 363, 466, 470 | still: ui/screens/cycle_report_document.dart:67, 171, 175
- [ ] "BBT and OPK are observations" | screens/doctor_report.dart:341 | still: ui/screens/doctor_report.dart:499
- [x] "BBT · …", "OPK …", "BBT readings · past 30 days" | screens/ttc.dart:114, 121, 127 | (labels fixed; the engine note "No OPKs are logged" is kept)
- [ ] "BBT (°C)" field | design/log_screen.dart:838 | still: ui/design/log_screen.dart:838, 1089
- [x] "BBT, tests, discharge…" | screens/assistant.dart:91
- [x] "OPK and temperature context", "OPKs can suggest an LH surge" | screens/onboarding_model.dart:53; screens/onboarding.dart:712
- [ ] Engine texts with BBT/OPK/LH (medical meaning, list before changing) | domain/engine/ttc.dart:125, 174, 245, 277; prediction_context.dart:180, 189; limits.dart:10 | kept on purpose: medical meaning (domain/engine)
- [ ] Content titles "BBT looks backward", "An OPK sees an LH rise" | domain/content/ttc_guide.dart:36, 42 | kept on purpose: medical meaning (domain/content)

Slogans and odd headings
- [x] "Your body, over time / Your patterns / Look for direction, not perfection" | screens/graphs.dart:63
- [x] "One cycle at a time", "What shows up most", "Your latest readings" | screens/graphs.dart:124, 162, 228
- [ ] "without judgment", "Three readings unlock the line", "Your rhythm will appear here" | screens/graphs.dart:132, 171, 242 | two are gone; "Three readings unlock the line" still: ui/screens/temperature.dart:94
- [x] "Your cycle, in context." | screens/cycle_report.dart:99
- [x] "Knowledge for your season / Read, ask, notice / Calm explanations…" | screens/insights.dart:89
- [x] "Bring the question you keep circling", "Chosen for your focus", "Collection 02" | screens/insights.dart:137, 248
- [x] "Track what you're on, and since when.", "Regimen history" | screens/contraception.dart:132
- [x] "Keep only what matters." | screens/trackers.dart:93
- [x] "Questions that deserve calm answers.", "What is taking shape" | screens/pregnancy.dart:210, 295
- [ ] "Growing steadily, one quiet day at a time." | design/summary_modes.dart:181 | still: ui/design/summary_modes.dart:181
- [x] "Relief notebook", "Six-window view" | screens/perimenopause.dart:87, 606
- [x] "Private companion", "Private by design" | screens/assistant.dart:425, 986
- [x] "Quietly on your device", "Your time, your rhythm" | screens/reminder_settings.dart:188, 220
- [x] "A clearer map of your changing body", "Make this feel like yours", "Build my baseline", "Shape my setup", "Your map", "Ready to notice what changes" | screens/onboarding.dart:293–1225
- [ ] "Android 12 and older" and other technical lines in Privacy | screens/settings.dart:411 | still: ui/screens/privacy.dart:277-278

Now wrong or out of date
- [x] "add … your pregnancy dating source in Settings" (must follow the new home) | design/summary_modes.dart:125 | (fixed: says You)
- [ ] "Turn them on in Settings": there is no such setting | design/summary_modes.dart:250, 265 | still: ui/design/summary_modes.dart:265 (card not reachable)
- [x] Consent line says answers are "editable from Settings": there is no profile editor | screens/onboarding.dart:1112
- [x] "Everything remains editable in Tracker settings": the areas cannot be edited | screens/onboarding.dart:758
- [x] "Credentials never enter … a backup", "Stored in Keychain or Keystore on native" (developer words) | screens/assistant.dart:653; screens/onboarding.dart:1152

## In the pictures but not in the app

The app has no feature or data for these. Do not add them without a decision.

These are not items of the old app. They stay open and are not in the counts at the top.

- [ ] You: "Last backup today, 09:12" and "backup encrypted" (no new cloud backups; only restore)
- [ ] You: "What you log 18 of 41" (the app has 14 sections you can hide, not single items)
- [ ] You: reminder names "Period and iron tablets" (no period reminder and no named medicine reminder)
- [ ] You: Apple Health "Not available yet" is right in meaning; there is no working import
- [ ] Privacy: "Encrypted backup On" (no backup is sent); "Partner sharing Off" is always off
- [ ] Privacy: "Hide in app switcher" switch (status only, per the brief)
- [ ] Cycle length: "3 cycles" choice (only 6 and 12)
- [ ] Cycle length: "Your usual range" band (only shortest and longest); "4 to 6 usually" for period (only an average)
- [ ] For your doctor: heavy days per period, strong pain on which days, missed usual activities, day petals
- [ ] For your doctor: Pain and Medicine switches (symptoms and contraception are always included)
- [ ] Medicine: pill packet, "Day 16 of 28", break start date (no packet start or length)
- [ ] Medicine: "Taken today" button (only a tag in the daily log)
- [ ] Medicine: "every day at 21:00" tied to the entry (reminder time is separate)
- [ ] Medicine: supplements such as iron tablets as entries (methods are contraception only)
- [ ] Trying: ovulation test strength and "Getting stronger. Test again tomorrow." (only positive or negative)
- [ ] Trying: fertile bars of different heights (no daily chance value)
- [ ] Trying: "Add a test" and "Temperature" shortcuts (new buttons to Log; fine if approved)
- [ ] Pregnancy: "Second trimester in 12 days"
- [ ] Perimenopause: symptom strength summed up as Strong/Medium/Mild (not computed)
- [ ] Perimenopause: "3 questions saved" (questions cannot be saved)
- [ ] Perimenopause: "Days with symptoms" by calendar month (app uses 28-day windows and a score)
- [ ] Learn: "For day 12 of your cycle" and article pictures
- [ ] Article: "Keep in mind" box and "3 sources, checked in 2026" (articles have no sources); picture text differs from the real article
- [ ] Setup: month calendar and "I don't remember" as drawn (app asks for up to 3 dates with a picker); 5-step progress (app has up to 20 steps)
- [ ] Unlock: "Forgot PIN?" (a PIN cannot be recovered)
- [ ] Missing from the pictures but needed: Assistant row on You (the brief asks for it); Delete icon text and lock-out message on Unlock

## Unclear

- [t] Dating source form (dropdown, date, save). Suggest: Pregnancy / Dates; when the goal is set to Pregnancy with no date, open it at once. The Pregnancy page must work with no date. Solved: a Dates page; with no date the page offers "Set the date". Not opened by itself. (test: pregnancy_test.dart)
- [x] "Private cycle report" PDF has things the doctor report lacks (patterns, flagged safety days, every cycle). Suggest: For your doctor gets a "Full report" switch that keeps the same content. Solved: "Full report" switch on For your doctor.
- [t] Flagged safety days from the last 90 days. New Cycles does not show them. Suggest: a safety notice at the top of Cycles with the dates. Solved: safety notice with dates at the top of Cycles. (test: cycle_details_test.dart)
- [x] "What repeats" detail and "Why this appeared". Suggest: a "What repeats" page with all patterns; each row opens in place. Solved: "What repeats" page; a row opens "Why this appeared".
- [x] Symptoms, Symptoms by phase, Temperature, Tests and Completeness have no entry on the new Cycles yet. Suggest: one row or small card each; show them even with no data so the empty text is reachable. Solved: rows under "More" on Cycles, shown also with no data.
- [x] Symptom domains and score in Perimenopause are not in the picture. Suggest: keep under "What you felt most", one row that opens a detail page. Solved: "Symptom score" card and "Symptom groups" row.
- [x] "Records left behind". Suggest: a notice on You when it exists, opening a page under Backup and export. Solved: notice on You and in Backup opens "Unreadable records".
- [x] "Clear imported health data" on Android (imports may have moved from the old app). Suggest: Backup and export, shown only if imported values exist. Solved: in Backup and export, only when imported values exist.
- [t] Apple Health row on Android. Suggest: show on iPhone only. Solved: the row is on iPhone only. (test: you_test.dart)
- [x] Widget status. Suggest: a line in Help and about. Solved: a line in Help and about.
- [ ] Profile answers from Setup (name, birth year, conditions, areas, goals for sleep and others) cannot be edited after Setup. Not asked for; note only. Not solved: still no profile editor.
- [ ] Partner viewer mode: nothing in this app turns it on, only moved data. No way to leave it except delete all data. Suggest: keep read-only states and say so on You. Partly: pages stay read-only, but You shows no notice until you tap.
- [ ] Ended pregnancy screens exist only in the gallery: the app has no way to record an end. Decide if this stays gallery-only. Open decision: still cannot be reached; the cards are tested in modes_test.dart.
- [t] Support sheet appears on system back, which iPhones do not have. Suggest: keep as is. Solved: kept as is. (test: today_modes_test.dart)
- [ ] Two Ko-fi places and a Play Store link (also shown on iPhone). Suggest: keep; review the store link on iPhone. Kept. The store link on iPhone is still to be reviewed.
- [x] Unused code: `TodayModel.insights`, `estimate` and hero eyebrow texts are not shown anywhere (screens/today_model.dart:222, 292). Suggest: delete with the old styles. Solved: the unused texts are gone from today_model.dart.
