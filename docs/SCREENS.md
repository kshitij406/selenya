# Screens: the full inventory

This list is how we prove the redesign lost nothing. Tick a box only after the item was opened and checked in the app.
Paths are under `mobile/lib/` (`screens/` = `ui/screens/`, `design/` = `ui/design/`, `components/` = `ui/components/`). Line numbers are from `design` at 24754f0.

Each line: what it is | now | new: page / section | setting key or data. "(unclear)" means see the last section. "(not reachable)" means the code is there but the app cannot show it today.

## App shell, start and lock (`app/app.dart`, `app/router.dart`)

- [ ] Loading screen "Loading Selenya" | now: app/app.dart:112 | new: System / Loading |
- [ ] "Moving your data to the new version" | now: app/app.dart:109 | new: System / Loading | old app data
- [ ] App locks when sent to the background, if a PIN is set | now: app/app.dart:57 | new: System / Unlock | pinHash
- [ ] Back button does nothing while locked | now: app/app.dart:83 | new: System / Unlock |
- [ ] Pages hidden in the app switcher while a PIN is set | now: app/app.dart:100 | new: Privacy and lock / status only, no switch | pinHash
- [ ] Follows the phone's light or dark mode (DESIGN.md also asks for a manual choice, which does not exist) | now: app/app.dart:70 | new: none |
- [ ] First run goes to Setup, and cannot be left until done | now: app/router.dart:80 | new: Setup | onboarded
- [ ] Tab bar: Summary, Calendar, Cycles | now: design/floating_tab_bar.dart:12 | new: tab bar |
- [ ] Tab bar button "Log today" (partner view: "See today's log") | now: app/router.dart:188 | new: tab bar | today's log
- [ ] Tap the current tab again to scroll to top | now: app/router.dart:126 | new: tab bar |
- [ ] Round back button on sub pages | now: components/basics.dart:242 | new: every sub page |
- [ ] Update notice "Selenya has been rebuilt", shown once, button "Got it" | now: screens/update_notice.dart:14 | new: System / Update notice |
- [ ] Notice line: your data has moved, old copy stays encrypted | now: screens/update_notice.dart:22 | new: System / Update notice |
- [ ] Notice line: no partner sharing (plus "delete the copy you shared" if shared) | now: screens/update_notice.dart:26 | new: System / Update notice | partnerShareCode
- [ ] Notice line: no new cloud backups, export a file | now: screens/update_notice.dart:31 | new: System / Update notice |
- [ ] Notice line: safer export files | now: screens/update_notice.dart:35 | new: System / Update notice |
- [ ] Notice line: reminders can be a little late | now: screens/update_notice.dart:39 | new: System / Update notice |
- [ ] Notice line, only for a Claude subscription token: assistant needs a new key | now: screens/update_notice.dart:44 | new: System / Update notice | vault: Anthropic key
- [ ] Support sheet "Enjoying Selenya?", shown once on the first system back from a tab | now: app/router.dart:162, screens/support_prompt.dart:44 | new: System / Support sheet | supportPromptShown
- [ ] Support sheet button "Rate on Play Store" (link) | now: screens/support_prompt.dart:55 | new: System / Support sheet |
- [ ] Support sheet button "Support on Ko-fi" (link) | now: screens/support_prompt.dart:57 | new: System / Support sheet |
- [ ] Support sheet "Not now" | now: screens/support_prompt.dart:72 | new: System / Support sheet |

## Startup error (`components/startup_error.dart`)

- [ ] Heading "Startup interrupted" | now: components/startup_error.dart:62 | new: System / Startup error |
- [ ] "Your data hasn't moved yet." with do-not-uninstall warning | now: components/startup_error.dart:67 | new: System / Startup error |
- [ ] "Selenya couldn't open." with "not deleted" text | now: components/startup_error.dart:68 | new: System / Startup error |
- [ ] Button "Try again" / "Reload Selenya" | now: components/startup_error.dart:87 | new: System / Startup error |
- [ ] List of unreadable records and what opening without them means | now: components/startup_error.dart:91 | new: System / Startup error | legacyUnreadable
- [ ] Extra warning when the PIN is one of them | now: components/startup_error.dart:97 | new: System / Startup error | pinHash, pinSalt
- [ ] Button "Continue without N records" | now: components/startup_error.dart:114 | new: System / Startup error | legacyUnreadable
- [ ] "Technical detail", selectable text | now: components/startup_error.dart:126 | new: System / Startup error |

## Unlock (`screens/pin_lock.dart`)

- [ ] Title "Enter PIN" | now: screens/pin_lock.dart:162 | new: Unlock |
- [ ] Four dots showing digits entered, shake on a wrong PIN | now: screens/pin_lock.dart:166 | new: Unlock / petals | pinSalt, pinHash
- [ ] Number pad 0 to 9 and Delete | now: screens/pin_lock.dart:222 | new: Unlock |
- [ ] Button "Unlock with Face ID" / "Unlock with biometrics" / "Checking…" | now: screens/pin_lock.dart:204 | new: Unlock | biometricLock
- [ ] Biometric prompt opens by itself | now: screens/pin_lock.dart:46 | new: Unlock | biometricLock
- [ ] Error "Biometric unlock was unavailable. Use your PIN." | now: screens/pin_lock.dart:107 | new: Unlock |
- [ ] "Too many attempts. Try again in Ns." (5 fails, 30 s doubling to 300 s) | now: screens/pin_lock.dart:216 | new: Unlock | pinFailCount, pinLockUntil

## Setup (`screens/onboarding.dart`, `screens/onboarding_model.dart`)

Frame
- [ ] Back button on each step | now: screens/onboarding.dart:219 | new: Setup / frame |
- [ ] Skip button on optional steps | now: screens/onboarding.dart:1371 | new: Setup / frame |
- [ ] Progress: chapter name, "N OF M", bar | now: screens/onboarding.dart:1420 | new: Setup / petals |
- [ ] Main button per step (text changes by step) | now: screens/onboarding.dart:259 | new: Setup / frame |
- [ ] "Please check" note for out-of-range numbers | now: screens/onboarding.dart:128 | new: Setup / errors |

Welcome
- [ ] Headline "A clearer map of your changing body.", art, "Build my baseline" | now: screens/onboarding.dart:293 | new: Setup / Welcome |
- [ ] Three principles: Local, Explainable, Optional | now: screens/onboarding.dart:1773 | new: Setup / Welcome |
- [ ] "Educational estimates only, not diagnosis or birth control." | now: screens/onboarding.dart:318 | new: Setup / Welcome |

Name, birth year, privacy, goal
- [ ] Name or nickname field (optional), Skip | now: screens/onboarding.dart:338 | new: Setup / Name | profile.displayName
- [ ] Birth year field, live "N years old" / "Age 13 or older" (13 to 100) | now: screens/onboarding.dart:374 | new: Setup / Birth year | birthYear, profile.birthYear
- [ ] "Why we ask" note | now: screens/onboarding.dart:397 | new: Setup / Birth year |
- [ ] Privacy cards: Core tracking (Local), Cloud account (Off), AI (Ask first) | now: screens/onboarding.dart:414 | new: Setup / Privacy |
- [ ] Under-18 notice: AI setup hidden | now: screens/onboarding.dart:438 | new: Setup / Privacy | age
- [ ] Consent tick "Store my selected health information locally" | now: screens/onboarding.dart:1996 | new: Setup / Privacy | consentLedger local-health-storage
- [ ] Link "Read the full privacy policy" | now: screens/onboarding.dart:451 | new: Setup / Privacy |
- [ ] Goal: cycle, trying, pregnancy, perimenopause | now: screens/onboarding.dart:474, onboarding_model.dart:42 | new: Setup / Goal | goal, profile.goals, primaryGoal

Cycle
- [ ] Contraception question, 11 answers with explanations; Skip = prefer not to say | now: screens/onboarding.dart:482, onboarding_model.dart:69 | new: Setup / Contraception | profile.reproductive.contraception
- [ ] "Fertility forecast paused" step (hormonal methods) | now: screens/onboarding.dart:612 | new: Setup / Contraception follow-up |
- [ ] Regularity: predictable, unpredictable, not sure | now: screens/onboarding.dart:524 | new: Setup / Cycle history | profile.cycle.regularity
- [ ] Apple Health card and import button, with result messages (not reachable: Health is unavailable) | now: screens/onboarding.dart:575 | new: Setup / Cycle history | health-import consent
- [ ] Three recent period start dates, each with date picker and clear | now: screens/onboarding.dart:538 | new: Setup / Cycle history | writes daily logs with flow "medium"
- [ ] Usual cycle length (days) | now: screens/onboarding.dart:557 | new: Setup / Cycle history | cycleLength, profile.cycle.typicalCycleLength
- [ ] Usual bleeding length (days) | now: screens/onboarding.dart:564 | new: Setup / Cycle history | profile.cycle.typicalPeriodLength

Pregnancy and trying
- [ ] Dating source choice, 5 options | now: screens/onboarding.dart:647, onboarding_model.dart:129 | new: Setup / Pregnancy date | profile.reproductive.pregnancyDating
- [ ] Date picker for that source | now: screens/onboarding.dart:658 | new: Setup / Pregnancy date | pregnancyLMP, profile.reproductive.pregnancyLmp
- [ ] "How many babies are you expecting?" 1, 2, 3+ | now: screens/onboarding.dart:670 | new: Setup / Babies | profile.reproductive.numberOfBabies
- [ ] "What this does not do" note | now: screens/onboarding.dart:677 | new: Setup / Pregnancy date |
- [ ] Month you started trying (month picker) | now: screens/onboarding.dart:698 | new: Setup / Trying since | profile.reproductive.tryingSince
- [ ] "Evidence, not certainty" note | now: screens/onboarding.dart:711 | new: Setup / Trying since |

Tracker and health
- [ ] Tracking areas, 8 chips, "N areas selected" | now: screens/onboarding.dart:732 | new: Setup / What to track | tracking areas
- [ ] Symptoms noticed today, 12 chips | now: screens/onboarding.dart:778 | new: Setup / Symptoms | profile.cycle.baselineSymptoms
- [ ] "An unlogged day is treated as missing" note | now: screens/onboarding.dart:786 | new: Setup / Symptoms |
- [ ] Conditions, 11 options | now: screens/onboarding.dart:802 | new: Setup / Conditions | profile.conditions
- [ ] Cycle signals, 7 chips | now: screens/onboarding.dart:825 | new: Setup / Cycle signals | profile.cycle.abnormalities
- [ ] "Any other changes?" 7 chips | now: screens/onboarding.dart:832 | new: Setup / Other changes | profile.cycle.hormonalSignals
- [ ] "Seek urgent care for severe symptoms." warning | now: screens/onboarding.dart:839 | new: Setup / Cycle signals |
- [ ] Sleep impact yes/no/not sure | now: screens/onboarding.dart:861 | new: Setup / Sleep impact | profile.wellbeing.sleepImpact
- [ ] Skin impact | now: screens/onboarding.dart:867 | new: Setup / Skin impact | profile.wellbeing.skinImpact
- [ ] Energy impact | now: screens/onboarding.dart:873 | new: Setup / Energy impact | profile.wellbeing.activityImpact
- [ ] Mood changes to track, 6 chips | now: screens/onboarding.dart:883 | new: Setup / Mood | profile.wellbeing.mentalHealthSignals
- [ ] Sexual-wellbeing goals (only if that area chosen), 5 chips | now: screens/onboarding.dart:891 | new: Setup / Sexual wellbeing | profile.wellbeing.sexualWellnessGoals
- [ ] Typical day activity, 5 options | now: screens/onboarding.dart:965 | new: Setup / Movement | profile.wellbeing.activityLevel
- [ ] Wearable question, 6 chips | now: screens/onboarding.dart:971 | new: Setup / Wearable | profile.wellbeing.wearable
- [ ] "Permission comes later" note (not reachable) | now: screens/onboarding.dart:978 | new: Setup / Wearable |
- [ ] Height and weight (optional, range checked) | now: screens/onboarding.dart:1004 | new: Setup / Measurements | profile.biometrics
- [ ] Sleep goals, 5 options, echoes your sleep answer | now: screens/onboarding.dart:1055 | new: Setup / Sleep goals | profile.wellbeing.sleepGoals

End
- [ ] Summary step: Pregnancy or Cycle (Paused/Learning), Daily tracker, Pattern insights, Health profile | now: screens/onboarding.dart:1065 | new: Setup / Summary |
- [ ] Note: conditions do not produce a condition result | now: screens/onboarding.dart:1116 | new: Setup / Summary |
- [ ] Assistant step (adults only): Anthropic or OpenAI | now: screens/onboarding.dart:1122 | new: Setup / Assistant | aiProvider
- [ ] API key field, subscription-token error | now: screens/onboarding.dart:1165 | new: Setup / Assistant | vault: AI key; assistant-sharing consent
- [ ] Model picker or field, key help text | now: screens/onboarding.dart:1180 | new: Setup / Assistant | aiModel, aiBaseUrl
- [ ] Buttons "Connect later" / Skip | now: screens/onboarding.dart:1131 | new: Setup / Assistant |
- [ ] Finish step: "Ready to notice what changes.", not-contraception statement, "Enter Selenya" / "Securing your baseline…" | now: screens/onboarding.dart:1217 | new: Setup / Finish | onboarded
- [ ] Error "Could not finish setup. Please try again." | now: screens/onboarding.dart:148 | new: Setup / errors |

## Summary (`screens/summary.dart`, `design/summary_screen.dart`, `screens/today_model.dart`)

- [ ] Date line and "Summary" title | now: design/summary_screen.dart:85 | new: Summary |
- [ ] Settings button | now: design/summary_screen.dart:87 | new: Summary / opens You |
- [ ] Partner notice "Viewing … cycle · read-only" (only migrated viewer phones) | now: design/summary_modes.dart:16 | new: Summary / top | partnerViewerMode, partnerViewerLabel
- [ ] Safety notice above everything | now: design/summary_screen.dart:96 | new: Summary / top | today's safety answers
- [ ] Week strip of day petals | now: design/summary_screen.dart:163 | new: Summary / Cycle card | logs
- [ ] Cycle ring, drag or tap a day, centre answer and note | now: design/summary_screen.dart:175 | new: Summary / Cycle card |
- [ ] Ring centre "Estimates are Paused, log your last period" (stale) | now: design/summary_screen.dart:204 | new: Summary / Cycle card |
- [ ] Ring centre "Log your first period" | now: design/summary_screen.dart:209 | new: Summary / Cycle card |
- [ ] Ring answers: Period, Fertile days, past the estimate, Period in, Any day, Period may start, Day N | now: design/summary_model.dart:204 | new: Summary / Cycle card |
- [ ] "Log period" liquid button / "Period logged" (hidden in partner view) | now: design/summary_screen.dart:186 | new: Summary / Cycle card | writes today's flow
- [ ] Start card "Let's pick this back up" or "Start with your dates" | now: design/summary_screen.dart:229, screens/today_model.dart:168 | new: Summary / notice |
- [ ] Late notice "A late estimate is not a diagnosis" | now: design/summary_screen.dart:238 | new: Summary / notice |
- [ ] Trying card, opens Trying to conceive | now: design/summary_modes.dart:64 | new: Summary / Trying card | goal
- [ ] Perimenopause card: score of 100, opens Perimenopause | now: design/summary_modes.dart:73 | new: Summary / Perimenopause card | logs
- [ ] Fertile days card: range, or Hidden (hormonal) or Unknown | now: design/summary_screen.dart:266 | new: Summary / Fertile days |
- [ ] Last period card: length and dates, or "None" | now: design/summary_screen.dart:286 | new: Summary / Last period | logs
- [ ] Highlights: one card per pattern with a per-day bar chart, "Association only." | now: design/summary_screen.dart:140, 336 | new: Summary / Highlights | logs
- [ ] "Your estimates": period estimate, basis and reason; opens cycle report (or Trying) | now: design/summary_screen.dart:312 | new: Summary / Estimate, opens Cycles (or Trying) | prediction
- [ ] Basis texts: forecasts paused / waiting for history / broad starting estimate / history plus signals / personal history | now: screens/today_model.dart:245 | new: Summary / Estimate |
- [ ] Reason messages: pregnancy, hormonal method, irregular, PCOS, perimenopause, few cycles, not a safe day, BBT shift, positive test | now: domain/engine/prediction_context.dart:107 | new: Summary / Estimate |
- [ ] "Read more" card: fertile window, midlife changes, or cycle phases article | now: design/summary_modes.dart:33 | new: Summary / Read more |
- [ ] "All articles and assistant" card | now: design/summary_modes.dart:25 | new: Summary / opens Learn |
- [ ] Footer "not a medical device … not contraception" | now: design/summary_screen.dart:24 | new: Summary / footer |
- [ ] Pregnancy, no dating source: card pointing to Settings | now: design/summary_modes.dart:124 | new: Summary / Pregnancy, opens Pregnancy or You (unclear) | pregnancy dating
- [ ] Pregnancy card: week and day, trimester, 40-week bar, "Based on …", "Log today" | now: design/summary_modes.dart:140 | new: Summary / Pregnancy | pregnancy dating
- [ ] Due date card with days left | now: design/summary_modes.dart:163 | new: Summary / Pregnancy |
- [ ] "Your daily log" card: count logged today | now: design/summary_modes.dart:112 | new: Summary / Pregnancy | today's log
- [ ] "What to expect at N weeks", opens Pregnancy | now: design/summary_modes.dart:178 | new: Summary / Read more |
- [ ] Ended pregnancy: "sorry for your loss" (loss only), "updates are off" card (not reachable) | now: design/summary_modes.dart:248 | new: Summary / Ended | no data for this exists
- [ ] Ended: "Feeling unwell or unsafe?" row (not reachable) | now: design/summary_modes.dart:233 | new: Summary / Ended |
- [ ] Ended: "Write something down" and "Predictions" rows (not reachable) | now: design/summary_modes.dart:258 | new: Summary / Ended |
- [ ] Loading "Loading summary" | now: screens/summary.dart:55 | new: System / Loading |

## Log (`screens/log.dart`, `design/log_screen.dart`, `design/safety_check.dart`)

- [ ] Header: Close, day name, date and cycle day, Save / Saved | now: design/log_screen.dart:353 | new: Log / header |
- [ ] "Not saved" notice | now: design/log_screen.dart:287 | new: Log / errors |
- [ ] "Not saved yet" notice with number limit errors | now: design/log_screen.dart:296 | new: Log / errors |
- [ ] Dialog "Not saved … free space" for one-tap changes | now: components/dialogs.dart:176 | new: System / dialog |
- [ ] Safety notice with headline, action, reasons, caveat | now: design/safety_check.dart:199 | new: Log / top | safety answers
- [ ] Safety headlines and actions for each urgency | now: domain/engine/safety.dart:7 | new: keep unchanged |
- [ ] Safety reasons (self-harm, heavy bleeding, pregnancy pain, etc.) | now: domain/engine/safety.dart:150 | new: keep unchanged |
- [ ] Row "Feeling unwell or unsafe?" with ticked count, opens in place | now: design/safety_check.dart:126 | new: Log / Safety | safetyCheckIn
- [ ] Self-harm question first | now: design/safety_check.dart:14 | new: Log / Safety | safetyCheckIn
- [ ] 9 safety questions | now: design/safety_check.dart:16 | new: Log / Safety | safetyCheckIn
- [ ] 4 pregnancy safety questions | now: design/safety_check.dart:29 | new: Log / Safety | safetyCheckIn
- [ ] "Answers are only used on this phone" text | now: design/safety_check.dart:162 | new: Log / Safety |
- [ ] Safety list opens by itself once per day | now: screens/log.dart:111 | new: Log / Safety | safetyListOpenedFor
- [ ] Flow: light, medium, heavy, clots; tap again to clear | now: design/log_screen.dart:482 | new: Log / Flow | flow
- [ ] "Imported · Apple Health" labels on imported fields | now: design/log_screen.dart:981 | new: Log | healthImports
- [ ] Symptoms with strength, "All symptoms" / "Fewer" | now: design/log_screen.dart:540 | new: Log / Body | symptoms, symptomRatings
- [ ] "How strong" optional detail (plain look only) | now: design/log_screen.dart:599 | new: Log / Body |
- [ ] "Routine effect" / "Hide effect" per symptom | now: design/log_screen.dart:587 | new: Log / Body | symptomRatings.impairment
- [ ] "More to log" and search field | now: design/log_screen.dart:311 | new: Log / More |
- [ ] Moods, "All moods" / "Fewer" | now: design/log_screen.dart:673 | new: Log / Mood | moods
- [ ] Discharge | now: design/log_screen.dart:418 | new: Log / Discharge | discharge
- [ ] Sex & drive | now: design/log_screen.dart:427 | new: Log / Sex and drive | intimacyEvents
- [ ] Temperature (BBT °C) | now: design/log_screen.dart:838 | new: Log / Fertility | bbt
- [ ] Ovulation test: positive, negative | now: design/log_screen.dart:853 | new: Log / Fertility | opk
- [ ] Pregnancy test | now: design/log_screen.dart:854 | new: Log / Fertility | pregnancyTest
- [ ] Digestion | now: design/log_screen.dart:440 | new: Log / Digestion | digestion
- [ ] Movement | now: design/log_screen.dart:449 | new: Log / Movement | activities
- [ ] Daily context | now: design/log_screen.dart:458 | new: Log / Daily context | lifestyle
- [ ] Sleep, Contraception, Care & medication groups | now: design/log_screen.dart:806 | new: Log / each group | events
- [ ] Weight, water, sleep minutes, steps | now: design/log_screen.dart:911 | new: Log / Measurements | weightKg, waterMl, sleepMinutes, steps
- [ ] Notes | now: design/log_screen.dart:962 | new: Log / Notes | notes
- [ ] "Check-in coverage": Mark complete | now: design/log_screen.dart:961 | new: Log / Complete | checkInComplete
- [ ] Read-only day view (partner): explanation, fields, "Nothing logged for this day.", Close | now: design/log_screen.dart:1066 | new: Log / read only | partnerViewerMode
- [ ] Plain look after an ended pregnancy (not reachable) | now: design/log_screen.dart:470 | new: Log |
- [ ] Loading "Loading log" | now: screens/log.dart:96 | new: System / Loading |

## Calendar (`screens/calendar.dart`, `design/calendar_screen.dart`)

- [ ] Year and month header; tap the title to pick a month | now: design/calendar_screen.dart:99 | new: Calendar |
- [ ] Previous and next arrows (60 months back, 24 ahead) | now: design/calendar_screen.dart:110 | new: Calendar |
- [ ] Month grid of day petals | now: design/calendar_screen.dart:141 | new: Calendar | logs, prediction
- [ ] Year grid of months | now: design/calendar_screen.dart:322 | new: Calendar / month picker |
- [ ] Legend: Period, Expected, May be fertile | now: design/calendar_screen.dart:356 | new: Calendar |
- [ ] "Today" button when in another month | now: design/calendar_screen.dart:188 | new: Calendar |
- [ ] Day card: date, cycle day, state words | now: design/calendar_screen.dart:227 | new: Calendar / Day |
- [ ] Day card: add or remove period button (hidden in partner view) | now: design/calendar_screen.dart:282 | new: Calendar / Day | flow
- [ ] Day card: logged symptom and mood tags | now: design/calendar_screen.dart:234 | new: Calendar / Day | symptoms, moods
- [ ] Day card: "Log this day" / "Edit this day" / "See this day" | now: design/calendar_screen.dart:305 | new: Calendar / Day, opens Log |
- [ ] Safety row (ended pregnancy only, not reachable) | now: design/calendar_screen.dart:120 | new: Calendar |
- [ ] "Fertility estimates must not be used as contraception." | now: design/calendar_screen.dart:127 | new: Calendar / footer |
- [ ] Loading "Loading calendar" | now: screens/calendar.dart:18 | new: System / Loading |

## Cycles, already new (`screens/cycles.dart`, `design/cycles_screen.dart`)

- [ ] "Last N cycles" / "Your history" header | now: design/cycles_screen.dart:51 | new: Cycles |
- [ ] "No completed cycle yet" | now: design/cycles_screen.dart:65 | new: Cycles / empty | period starts
- [ ] Cycle length card: 6-cycle average, range, bars by month (not yet tappable) | now: design/cycles_screen.dart:171 | new: Cycles / opens Cycle length | period starts
- [ ] History rows of day petals, current and past cycles (no heading tap) | now: design/cycles_screen.dart:338 | new: Cycles / History | logs
- [ ] "What repeats": up to 4 patterns, each opens the cycle report | now: design/cycles_screen.dart:116 | new: Cycles / What repeats, opens pattern detail (unclear) | patterns
- [ ] "Patterns need at least three entries across two completed cycles" | now: design/cycles_screen.dart:119 | new: Cycles / empty |
- [ ] "More" row: Cycle report | now: design/cycles_screen.dart:85 | new: remove once the report section below is placed |
- [ ] "More" row: Graphs | now: design/cycles_screen.dart:90 | new: remove once the Graphs section below is placed |
- [ ] "More" row: Doctor summary | now: design/cycles_screen.dart:96 | new: Cycles / For your doctor |
- [ ] Ended pregnancy: safety row and "Past bleeding" (not reachable) | now: design/cycles_screen.dart:60, 244 | new: Cycles / Ended |
- [ ] Loading "Loading cycles" | now: screens/cycles.dart:19 | new: System / Loading |

## Old Graphs page (`screens/graphs.dart`, `screens/graphs_painters.dart`)

Delete only when every line is placed. Data is from daily logs.

- [ ] Title "Your patterns" and intro | now: screens/graphs.dart:62 | new: Cycles / title only |
- [ ] "Create a doctor-ready summary" banner | now: screens/graphs.dart:67, 276 | new: Cycles / For your doctor row |
- [ ] Number: Average cycle (6 or 12) | now: screens/graphs.dart:90 | new: Cycle length / big number |
- [ ] Number: Recent variation (range in days) | now: screens/graphs.dart:98 | new: Cycle length / beside average |
- [ ] Switch 6 / 12 cycles (changes the two numbers and the bars) | now: screens/graphs.dart:576 | new: Cycle length / segmented control | not saved
- [ ] Bar chart "One cycle at a time", value per bar, most recent highlighted | now: screens/graphs.dart:137, 616 | new: Cycle length / chart |
- [ ] Axis: first date and "Most recent" | now: screens/graphs.dart:138 | new: Cycle length / chart |
- [ ] Trend sentence (more cycles needed / no direction / lengthening or shortening by N days per cycle) | now: screens/graphs.dart:113 | new: Cycle length / under chart |
- [ ] Window method note | now: screens/graphs.dart:139, domain/engine/stats.dart:158 | new: Cycle length / How this is counted |
- [ ] Empty "Your rhythm will appear here" | now: screens/graphs.dart:132 | new: Cycle length / empty |
- [ ] Bleeding: "N episodes" | now: screens/graphs.dart:147 | new: Bleeding / header |
- [ ] Bleeding: tile per episode (days, start date, drop mark for clots) | now: screens/graphs.dart:745 | new: Bleeding / chart |
- [ ] Bleeding method note | now: screens/graphs.dart:155, domain/engine/stats.dart:213 | new: Bleeding / How this is counted |
- [ ] Empty "Flow history will appear here" (under 2 episodes) | now: screens/graphs.dart:151 | new: Bleeding / empty |
- [ ] Symptoms: top 6 ranked bars with counts (all time) | now: screens/graphs.dart:180, 804 | new: Symptoms / chart |
- [ ] Empty "No patterns yet" | now: screens/graphs.dart:170 | new: Symptoms / empty |
- [ ] Symptoms by phase: "N complete" check-ins | now: screens/graphs.dart:194 | new: Symptoms by phase / header |
- [ ] Symptoms by phase: 5 rows, signal, phase, n/total | now: screens/graphs.dart:207 | new: Symptoms by phase / rows |
- [ ] "Unlogged and partial days are excluded … not proof" | now: screens/graphs.dart:212 | new: Symptoms by phase / note |
- [ ] Empty "No comparable phase summary yet" | now: screens/graphs.dart:198 | new: Symptoms by phase / empty |
- [ ] Temperature: latest reading | now: screens/graphs.dart:232 | new: Temperature / big number | bbt
- [ ] Temperature: line chart of last 30 readings (within last 60 signal days) | now: screens/graphs.dart:257, graphs_painters.dart:187 | new: Temperature / chart | bbt
- [ ] Temperature: first and last dates, spoken range | now: screens/graphs.dart:261, 250 | new: Temperature / chart |
- [ ] Number "Positive OPK logs" | now: screens/graphs.dart:939 | new: Ovulation tests / big number (today only shows when 3+ temperatures exist) | opk
- [ ] "Observations … does not confirm exact ovulation or pregnancy" | now: screens/graphs.dart:264 | new: Temperature and Ovulation tests / note |
- [ ] Empty "Three readings unlock the line" | now: screens/graphs.dart:242 | new: Temperature / empty |
- [ ] Data completeness · 90 days: percent complete | now: screens/graphs.dart:994 | new: Data completeness / big number | checkInComplete
- [ ] Complete check-ins and days with any entry | now: screens/graphs.dart:1005 | new: Data completeness / text |
- [ ] Two-layer bar (any entry, complete) | now: screens/graphs.dart:1019 | new: Data completeness / petals |
- [ ] Completeness method note | now: screens/graphs.dart:1029, domain/engine/stats.dart:299 | new: Data completeness / How this is counted |
- [ ] Loading "Loading trends" | now: screens/graphs.dart:55 | new: System / Loading |
- [ ] Decorations (rings, leaves, orbit, dashed boxes) | now: screens/graphs_painters.dart:33 | new: remove |

## Private cycle report (`screens/cycle_report.dart`, `screens/cycle_report_export.dart`)

- [ ] Title and close | now: screens/cycle_report.dart:48 | new: Cycles |
- [ ] Share button (iPhone only) | now: screens/cycle_report.dart:55 | new: For your doctor / share (unclear) |
- [ ] Print button in header | now: screens/cycle_report.dart:62 | new: For your doctor / print (unclear) |
- [ ] "Print or save as PDF" button | now: screens/cycle_report.dart:305 | new: For your doctor (unclear) |
- [ ] Errors "report export sheet could not open" / "share sheet could not open" | now: screens/cycle_report_export.dart:15, 20 | new: For your doctor / error |
- [ ] "Building your report" | now: screens/cycle_report.dart:71 | new: System / Loading |
- [ ] Safety notice from the last 90 days, with date and headline of each flagged day | now: screens/cycle_report.dart:89 | new: Cycles / top (unclear) | safetyCheckIn
- [ ] "Generated <date>" and big average days | now: screens/cycle_report.dart:98, 108 | new: Cycle length / big number |
- [ ] Contraception context note for the window | now: screens/cycle_report.dart:126, 366 | new: Cycles and Cycle length / note; also in PDF | contraception history
- [ ] "N completed cycles" | now: screens/cycle_report.dart:133 | new: Cycle length / header |
- [ ] Number: shortest–longest cycle | now: screens/cycle_report.dart:141 | new: Cycle length / range |
- [ ] Number: average logged bleeding days | now: screens/cycle_report.dart:145 | new: Bleeding / big number |
- [ ] Number: complete check-ins, last 90 | now: screens/cycle_report.dart:149 | new: Data completeness |
- [ ] Number: complete-check-in coverage % | now: screens/cycle_report.dart:153 | new: Data completeness |
- [ ] Six vs twelve cycles: average, sample size, direction | now: screens/cycle_report.dart:159 | new: Cycle length / 6 and 12 switch |
- [ ] "Window stays fixed … not a forecast" note | now: screens/cycle_report.dart:359 | new: Cycle length / How this is counted |
- [ ] Cycle rhythm bars (up to 12) and empty "No completed cycle yet" | now: screens/cycle_report.dart:181, 185 | new: Cycle length / chart |
- [ ] Bleeding history tiles, days and heaviest flow | now: screens/cycle_report.dart:211 | new: Bleeding / chart |
- [ ] Empty "No flow episodes logged yet" and method note | now: screens/cycle_report.dart:206, 212 | new: Bleeding / empty, note |
- [ ] Patterns: "N found", cards with title, confidence, summary | now: screens/cycle_report.dart:221, 236 | new: Cycles / What repeats (all, not only 4) | patterns
- [ ] Pattern card opens "Why this appeared" | now: screens/cycle_report.dart:239, 694 | new: pattern detail (unclear) |
- [ ] Co-occurrence patterns ("often share a day"), left out of new Cycles | now: domain/engine/patterns.dart:429 | new: Symptoms / logged together |
- [ ] Empty "No repeatable pattern yet" | now: screens/cycle_report.dart:227 | new: Cycles / What repeats |
- [ ] Symptoms by phase rows with number of cycles, empty, note | now: screens/cycle_report.dart:249 | new: Symptoms by phase |
- [ ] Most logged: all signals, all time, bars | now: screens/cycle_report.dart:269 | new: Symptoms / Most logged |
- [ ] Empty "Symptoms, moods, and events will appear here" | now: screens/cycle_report.dart:275 | new: Symptoms / empty |
- [ ] Fertility observations: BBT readings, positive OPK logs, note | now: screens/cycle_report.dart:286 | new: Temperature, Ovulation tests |
- [ ] Closing method and "bring the original dates" note | now: screens/cycle_report.dart:303, 371 | new: Cycles / How this is counted |
- [ ] PDF "Private cycle report": safety, flagged days, contraception, at a glance, six vs twelve, every cycle, bleeding, patterns with explanation, phases, most logged, fertility, methodology | now: screens/cycle_report.dart:376 | new: For your doctor / full report option (unclear) |
- [ ] PDF page footer "Selenya · page N of M" | now: services/report_pdf.dart:110 | new: keep |

## Doctor report (`screens/doctor_report.dart`)

- [ ] Title, close, Share (iPhone), Print | now: screens/doctor_report.dart:65 | new: For your doctor / header and main button |
- [ ] Export error | now: screens/doctor_report.dart:101 | new: For your doctor / error |
- [ ] "Cycle summary", generated date, age, "from self-reported data", covered range | now: screens/doctor_report.dart:107, 250 | new: For your doctor / preview | birthYear
- [ ] Range choice: 30 days, 3, 6 (default), 12 months, All time, Custom | now: screens/doctor_report.dart:282, domain/date_range.dart:24 | new: For your doctor / dates | not saved
- [ ] Custom From and To date pickers | now: screens/doctor_report.dart:304 | new: For your doctor / dates |
- [ ] "N logged days of M · outside not included · tracking began" | now: screens/doctor_report.dart:324 | new: For your doctor / dates |
- [ ] Switch: Mood and mental-health entries (off) | now: screens/doctor_report.dart:129 | new: For your doctor / include | not saved
- [ ] Switch: Sexual and intimacy entries (off) | now: screens/doctor_report.dart:135 | new: For your doctor / include | not saved
- [ ] Switch: Pregnancy and ovulation test entries (off) | now: screens/doctor_report.dart:140 | new: For your doctor / include | not saved
- [ ] Rows: range, entries, complete check-ins, any-entry days | now: screens/doctor_report.dart:172 | new: For your doctor / preview |
- [ ] Row: current contraception context | now: screens/doctor_report.dart:190, 361 | new: For your doctor / preview | contraception history or profile
- [ ] Rows: periods logged, 6 and 12 cycle average, average bleeding | now: screens/doctor_report.dart:192 | new: For your doctor / preview |
- [ ] Row: cycle regularity (or "Not enough data") | now: screens/doctor_report.dart:200 | new: For your doctor / preview |
- [ ] Row: next period estimate (or "Paused for current context") | now: screens/doctor_report.dart:207 | new: For your doctor / preview | cycleLength
- [ ] Most-reported symptoms (8), "None logged." | now: screens/doctor_report.dart:215 | new: For your doctor / preview |
- [ ] Symptom-phase summary, "Not enough complete check-ins" | now: screens/doctor_report.dart:221 | new: For your doctor / preview |
- [ ] Included mood, intimacy and test counts | now: screens/doctor_report.dart:233 | new: For your doctor / preview |
- [ ] Methodology and limits | now: screens/doctor_report.dart:336 | new: For your doctor / preview |
- [ ] Disclaimer | now: screens/doctor_report.dart:348 | new: For your doctor / preview |
- [ ] Printed PDF of the same, black on white | now: screens/doctor_report.dart:255 | new: For your doctor / Share as PDF |

## Learn (`screens/insights.dart`, `screens/article.dart`)

Overlap: none of the statistics are here. It only repeats the assistant entry (also in Settings) and the article links on Summary.

- [ ] Title "Read, ask, notice" and intro | now: screens/insights.dart:89 | new: Learn / title only |
- [ ] Assistant banner | now: screens/insights.dart:206 | new: Learn / Assistant row (suggest only when a key is set) | vault: AI keys
- [ ] Search field and clear button | now: screens/insights.dart:388, 402 | new: Learn / Search |
- [ ] Category chips that jump to a section | now: screens/insights.dart:449 | new: Learn / Topics |
- [ ] Sections per category with count; your goal's one first, "Chosen for your focus" | now: screens/insights.dart:137 | new: Learn / featured and Topics | goal
- [ ] 8 article cards: title, minutes | now: screens/insights.dart:648, domain/content/articles.dart:30 | new: Learn / topic list |
- [ ] "◆ Saved" mark on saved articles | now: screens/insights.dart:711 | new: Learn / topic list | bookmarks
- [ ] "Results for …" / "Nothing matched yet" | now: screens/insights.dart:170 | new: Learn / Search |
- [ ] "Try a broader word, or ask Selenya AI" | now: screens/insights.dart:187 | new: Learn / empty |
- [ ] Article: category, title, minutes, text | now: screens/article.dart:31 | new: Article | slug
- [ ] Article: save star | now: screens/article.dart:92 | new: Article / Save | bookmarks
- [ ] "Educational content only, not medical advice" | now: screens/article.dart:60 | new: Article / footer |
- [ ] Unknown article shows an empty page | now: screens/article.dart:20 | new: Article |

## Settings (`screens/settings.dart`, `screens/settings_actions.dart`)

- [ ] Title "Settings" and status message card after actions | now: screens/settings.dart:394, 396 | new: You; each page shows its own result |
- [ ] Loading "Loading settings" | now: screens/settings.dart:384 | new: System / Loading |
- [ ] Partner view refusal "can only be read here" | now: screens/settings.dart:137, app/providers.dart:149 | new: You / notice |

Goal and pregnancy date
- [ ] Goal: Cycle tracking, Trying to conceive, Pregnancy, Perimenopause | now: screens/settings.dart:538 | new: You / goal | goal, profile.primaryGoal
- [ ] Goal result messages and failure | now: screens/settings_actions.dart:74 | new: You / goal |
- [ ] Dating source dropdown (pregnancy goal) | now: screens/settings.dart:451 | new: Pregnancy / Dates (unclear) | profile.reproductive.pregnancyDating
- [ ] Dating date picker with clear | now: screens/settings.dart:636 | new: Pregnancy / Dates | pregnancyLMP
- [ ] "Current dating status": Provisional / Clinician assigned | now: screens/settings.dart:646 | new: Pregnancy / Dates |
- [ ] "Update pregnancy timeline" Save, with results (cleared / provisional / clinician) | now: screens/settings.dart:654, settings_actions.dart:90 | new: Pregnancy / Dates |
- [ ] "Pregnancy week & checklist" row, or "add dating source first" | now: screens/settings.dart:670 | new: You / Pregnancy row (unclear) |

Personalize
- [ ] "Customize daily trackers" | now: screens/settings.dart:579 | new: You / What you log |
- [ ] "Cycle report & patterns" | now: screens/settings.dart:584 | new: Cycles tab |
- [ ] "Contraception & medication history" | now: screens/settings.dart:589 | new: You / Medicine |
- [ ] "App icon" row (only if the phone supports it) | now: screens/settings.dart:595 | new: You / App icon |
- [ ] "TTC daily guide" (trying goal) | now: screens/settings.dart:601 | new: You / Trying to conceive |
- [ ] "Perimenopause timeline" (peri goal) | now: screens/settings.dart:607 | new: You / Perimenopause |
- [ ] App icon dialog: icons with pictures, Cancel | now: screens/settings.dart:866 | new: App icon |
- [ ] App icon warning (iPhone / Android) | now: screens/settings.dart:874 | new: App icon |
- [ ] "App icon changed to …" / could not be changed | now: screens/settings.dart:189 | new: App icon | phone setting

Privacy & lock
- [ ] Note about app switcher and Android screenshots | now: screens/settings.dart:410 | new: Privacy and lock / status |
- [ ] PIN lock on/off row | now: screens/settings.dart:414 | new: Privacy and lock / PIN switch | pinHash, pinSalt
- [ ] Dialog "Choose a 4-digit PIN" (forgotten PIN cannot be recovered), Set PIN, Cancel | now: screens/settings.dart:147 | new: Privacy and lock / set PIN |
- [ ] "PIN must be 4 digits." / enabled / removed / failed | now: screens/settings_actions.dart:115 | new: Privacy and lock |
- [ ] Biometric unlock row: On, Available, Unavailable, Checking | now: screens/settings.dart:419 | new: Privacy and lock / Face ID or fingerprint switch | biometricLock
- [ ] "Set a PIN first", "No enrolled biometric", "cancelled", on/off messages | now: screens/settings.dart:163 | new: Privacy and lock |
- [ ] Biometric prompt "Confirm biometric unlock for Selenya" | now: screens/settings.dart:173 | new: Privacy and lock |
- [ ] "Secret storage" status row | now: screens/settings.dart:433 | new: Privacy and lock, only when something is wrong |

Device
- [ ] "Import period history from Apple Health" (iPhone; shows Unavailable) | now: screens/settings.dart:687 | new: You / Apple Health | health-import consent
- [ ] "Import other Apple Health data" (iPhone; shows Unavailable) | now: screens/settings.dart:696 | new: Apple Health |
- [ ] Import result and failure messages (not reachable) | now: screens/settings.dart:334, 366 | new: Apple Health |
- [ ] "Clear imported health data" (both platforms), results | now: screens/settings.dart:719, 376 | new: Apple Health; Android needs a home (unclear) | healthImports
- [ ] "Kept your entry over the import" list (not reachable) | now: screens/settings.dart:747 | new: Apple Health |
- [ ] Import privacy note (iPhone) | now: screens/settings.dart:725 | new: Apple Health |
- [ ] Home-screen widget status row | now: screens/settings.dart:710 | new: Help and about / status (unclear) |

Data and backup
- [ ] "Export a backup file" (not encrypted), result, share sheet | now: screens/settings.dart:328, 197 | new: Backup and export |
- [ ] "Export encrypted" | now: screens/settings.dart:332 | new: Backup and export |
- [ ] Dialog "Choose a passphrase" (cannot be recovered) | now: screens/settings.dart:206 | new: Backup and export |
- [ ] "Import from file" (file picker), "Imported N days", "Import failed." | now: screens/settings.dart:453, 221 | new: Backup and export |
- [ ] Dialog "Passphrase for this file" | now: screens/settings.dart:230 | new: Backup and export |
- [ ] "Restore from cloud backup" | now: screens/settings.dart:455 | new: Backup and export |
- [ ] Dialog "Backup server address" | now: screens/settings.dart:242 | new: Backup and export | backupEndpoint
- [ ] Dialog "Recovery code" | now: screens/settings.dart:250 | new: Backup and export | recoveryCode
- [ ] Restore errors: no backup found, failed (code), unexpected reply, wrong passphrase, not an export file | now: data/relay.dart:60, data/transfer.dart:67, data/crypto.dart:71 | new: Backup and export / errors |

Partner, old records, delete
- [ ] "Partner sharing is not available in this version" text and row | now: screens/settings.dart:464, 469 | new: You / Partner sharing |
- [ ] "Delete the shared copy" (only if shared), results | now: screens/settings.dart:475, 264 | new: Partner sharing | partnerShareCode, backupEndpoint
- [ ] "Records left behind" card with list (only after a partial move) | now: screens/settings.dart:505 | new: Backup and export / Unreadable records (unclear) | legacyUnreadable
- [ ] "Try to read them again" and its results | now: screens/settings.dart:512 | new: same | legacyUnreadable
- [ ] "Delete all data" | now: screens/settings.dart:487 | new: Privacy and lock / Delete all data |
- [ ] Confirm dialog "Delete all data?" (also server copies) | now: screens/settings.dart:270 | new: Privacy and lock | all data, reminders, widget
- [ ] Dialog "Your data was deleted here only" | now: screens/settings.dart:287, settings_actions.dart:155 | new: Privacy and lock |
- [ ] "Your data could not be deleted." | now: screens/settings.dart:294 | new: Privacy and lock |

Assistant
- [ ] "Open Selenya AI" row with provider state | now: screens/settings.dart:772 | new: You / Assistant | aiProvider, vault
- [ ] "Remove saved credential" row and messages | now: screens/settings.dart:786, 303 | new: Assistant / settings | vault: AI key, aiKey

About
- [ ] "Selenya exists because …" text | now: screens/settings.dart:803 | new: Help and about |
- [ ] Privacy policy link | now: screens/settings.dart:808 | new: Help and about; also Privacy and lock |
- [ ] Source code link (AGPL-3.0) | now: screens/settings.dart:809 | new: Help and about |
- [ ] "Open-source licences" (licence page) | now: screens/settings.dart:811 | new: Help and about |
- [ ] "Contact & links" open/close | now: screens/settings.dart:821 | new: Help and about / Contact |
- [ ] Email link | now: screens/settings.dart:827 | new: Help and about |
- [ ] Website link | now: screens/settings.dart:831 | new: Help and about |
- [ ] GitHub link | now: screens/settings.dart:833 | new: Help and about |
- [ ] LinkedIn link | now: screens/settings.dart:838 | new: Help and about |
- [ ] Instagram link | now: screens/settings.dart:843 | new: Help and about |
- [ ] Ko-fi link | now: screens/settings.dart:847 | new: Help and about |
- [ ] Footer: open source, based on Lunara, not affiliated with Flo, not a medical device, removing the app deletes history | now: screens/settings.dart:491 | new: Help and about (keep the Lunara line) |

## Reminders (`screens/reminder_settings.dart`, inside Settings)

- [ ] Heading with state: Saving, Unavailable, Blocked, Ready, Off; "N active" | now: screens/reminder_settings.dart:87, 220 | new: Reminders / header | permissions.notifications
- [ ] "No account or server is used" / "cannot be delivered yet" text | now: screens/reminder_settings.dart:225 | new: Reminders |
- [ ] Switch "Private previews" with both explanations | now: screens/reminder_settings.dart:103 | new: Reminders; also status in Privacy and lock | reminder settings blob
- [ ] Switch "Quiet hours" | now: screens/reminder_settings.dart:119 | new: Reminders / Quiet hours |
- [ ] Quiet hours From and Until time pickers | now: screens/reminder_settings.dart:246 | new: Reminders / Quiet hours |
- [ ] Reminder: Cycle check-in (switch, time) | now: screens/reminder_settings.dart:134, domain/engine/reminder_preferences.dart:50 | new: Reminders / row |
- [ ] Reminder: Contraception routine | now: domain/engine/reminder_preferences.dart:61 | new: Reminders; also Medicine |
- [ ] Reminder: Medication | now: domain/engine/reminder_preferences.dart:72 | new: Reminders; also Medicine |
- [ ] Reminder: Basal temperature | now: domain/engine/reminder_preferences.dart:83 | new: Reminders |
- [ ] Reminder: Ovulation test | now: domain/engine/reminder_preferences.dart:94 | new: Reminders |
- [ ] Reminder: Pregnancy week (weekly) | now: domain/engine/reminder_preferences.dart:105 | new: Reminders |
- [ ] Reminder: Lifestyle check-in | now: domain/engine/reminder_preferences.dart:116 | new: Reminders |
- [ ] Time picker for each reminder (off when the reminder is off) | now: screens/reminder_settings.dart:340 | new: Reminders |
- [ ] "A notification never confirms fertility, pregnancy …" | now: screens/reminder_settings.dart:139 | new: Reminders / footer |
- [ ] Result messages: saved not delivered, all off, blocked, updated, could not update | now: screens/settings_actions.dart:212, reminder_settings.dart:44 | new: Reminders | reminderEmail, reminderTime removed on save
- [ ] Phone permission request when a reminder is turned on | now: screens/reminder_settings.dart:366 | new: Reminders | notifications consent
- [ ] Notification texts (private and by kind) | now: domain/engine/reminders.dart:466 | new: keep |
- [ ] Notification actions "Done" and "Snooze 15 min" | now: services/notifications.dart:29, 62 | new: keep | reminder settings blob
- [ ] Tapping a pregnancy reminder opens the pregnancy guide | now: app/reminders.dart:76 | new: Pregnancy |

## Home-screen widget (Android)

- [ ] Cycle widget: day / period / ovulation headline and next-period detail | now: domain/widget_snapshot.dart:84 | new: keep | prediction
- [ ] Pregnancy widget: week and days to due date | now: domain/widget_snapshot.dart:57 | new: keep | pregnancy dating

## What you log (`screens/trackers.dart`)

- [ ] Title, close without saving, intro | now: screens/trackers.dart:88 | new: What you log |
- [ ] "N visible" | now: screens/trackers.dart:105 | new: What you log / header |
- [ ] Section rows with description and item count (14 sections) | now: screens/trackers.dart:180, domain/content/tracker_catalog.dart:31 | new: What you log / rows | tracker customization
- [ ] Move up and move down | now: screens/trackers.dart:195 | new: What you log | tracker customization
- [ ] Show/hide switch (at least one stays on) | now: screens/trackers.dart:201 | new: What you log | tracker customization
- [ ] "Hiding … keeps all entries" note | now: screens/trackers.dart:128 | new: What you log |
- [ ] "Save tracker layout" (dialog if it fails) | now: screens/trackers.dart:134 | new: What you log |
- [ ] "Restore default order" | now: screens/trackers.dart:136 | new: What you log |
- [ ] Partner read-only note | now: screens/trackers.dart:132 | new: What you log |

## Medicine (`screens/contraception.dart`)

- [ ] Title, close, intro "Track what you're on" | now: screens/contraception.dart:128 | new: Medicine |
- [ ] Current list, "N active", "No active regimen recorded." | now: screens/contraception.dart:144 | new: Medicine / main card | contraception regimens
- [ ] Row: method, product, since, next renewal, notes | now: screens/contraception.dart:150 | new: Medicine |
- [ ] "End" button | now: screens/contraception.dart:164 | new: Medicine / entry | endDate
- [ ] "Delete" button | now: screens/contraception.dart:122 | new: Medicine / entry |
- [ ] Confirm "Delete this entry?" | now: screens/contraception.dart:98 | new: Medicine / dialog |
- [ ] Add form: method dropdown | now: screens/contraception.dart:223 | new: Medicine / Add (+) | regimen.method
- [ ] Add form: product name | now: screens/contraception.dart:241 | new: Medicine / Add | productName
- [ ] Add form: start date | now: screens/contraception.dart:251 | new: Medicine / Add | startDate
- [ ] Add form: renewal interval days | now: screens/contraception.dart:258 | new: Medicine / Add | renewalIntervalDays, nextRenewalDate
- [ ] Add form: notes | now: screens/contraception.dart:274 | new: Medicine / Add | notes
- [ ] "Add regimen" button, errors "Add a start date." and interval limit | now: screens/contraception.dart:188, 66 | new: Medicine / Add |
- [ ] Past list with dates and Delete | now: screens/contraception.dart:194 | new: Medicine / Before |
- [ ] Partner read-only note | now: screens/contraception.dart:178 | new: Medicine |
- [ ] "Stored locally, encrypted …" note | now: screens/contraception.dart:209 | new: Medicine / footer |

## Trying to conceive (`screens/ttc.dart`)

- [ ] Title, close, "Reading your cycle" | now: screens/ttc.dart:24 | new: Trying to conceive |
- [ ] Today: date, day label (More data needed / Outside / Higher-fertility / Within) and reason | now: screens/ttc.dart:62, domain/engine/ttc.dart:153 | new: Trying to conceive / subtitle |
- [ ] 7-day window strip with today and ovulation | now: screens/ttc.dart:81 | new: Trying to conceive / Likely fertile days |
- [ ] "Estimated ovulation … ±N days" | now: screens/ttc.dart:92 | new: same |
- [ ] Empty "More cycle history needed" | now: screens/ttc.dart:99 | new: same / empty |
- [ ] Number: days with sex in window | now: screens/ttc.dart:108 | new: Trying to conceive / card | intimacyEvents
- [ ] Number: prenatal vitamin days of 14 | now: screens/ttc.dart:112 | new: Prenatal vitamin | events
- [ ] Number: temperature readings, 30 days | now: screens/ttc.dart:114 | new: Temperature | bbt
- [ ] Number: ovulation tests this cycle | now: screens/ttc.dart:115 | new: Ovulation tests | opk
- [ ] Temperature status, explanation, latest shift date | now: screens/ttc.dart:121 | new: Temperature |
- [ ] Ovulation test explanation and last positive | now: screens/ttc.dart:127 | new: Ovulation tests |
- [ ] Pregnancy-test timing: marker date, message, expected period | now: screens/ttc.dart:133, domain/engine/ttc.dart:201 | new: When to take a pregnancy test |
- [ ] 6 guide cards, each opens, with "Read source" link | now: screens/ttc.dart:145, domain/content/ttc_guide.dart:30 | new: Trying to conceive / Learn rows |
- [ ] 4 source links | now: screens/ttc.dart:162, domain/content/ttc_guide.dart:68 | new: Trying to conceive / Sources |
- [ ] Notes and "not contraception" | now: screens/ttc.dart:168 | new: Trying to conceive / footer |

## Pregnancy (`screens/pregnancy.dart`)

- [ ] "Check the pregnancy date" (missing or out of window) | now: screens/pregnancy.dart:87 | new: Pregnancy / empty |
- [ ] Safety notice | now: screens/pregnancy.dart:115 | new: Pregnancy / top | today's safety answers
- [ ] Trimester, "N weeks, N days." | now: screens/pregnancy.dart:139 | new: Pregnancy / ring centre |
- [ ] Due date (estimated or not) and days left | now: screens/pregnancy.dart:144 | new: Pregnancy / ring |
- [ ] Dating source and "Provisional until reviewed" / "Clinician assigned" | now: screens/pregnancy.dart:151 | new: Pregnancy / under ring |
- [ ] Progress bar of 280 days | now: screens/pregnancy.dart:155 | new: Pregnancy / 40-week ring |
- [ ] Tabs: This week, Checklist, Questions | now: screens/pregnancy.dart:41 | new: Pregnancy / segmented control |
- [ ] Previous and next week (0 to 42) | now: screens/pregnancy.dart:174 | new: Pregnancy / week |
- [ ] "Return to your current week" | now: screens/pregnancy.dart:201 | new: Pregnancy / week |
- [ ] Week: title, development | now: screens/pregnancy.dart:214 | new: Pregnancy / Your baby |
- [ ] Week: your body, overview | now: screens/pregnancy.dart:221 | new: Pregnancy / You |
- [ ] Week: "One useful focus", care team comes first | now: screens/pregnancy.dart:228 | new: Pregnancy / This week |
- [ ] Urgent-care warning on every week | now: screens/pregnancy.dart:240 | new: Pregnancy / keep word for word |
- [ ] Checklist: "N% complete", bar, intro | now: screens/pregnancy.dart:260 | new: Pregnancy / To do |
- [ ] 4 checklist groups with tick rows and detail | now: screens/pregnancy.dart:278, domain/content/pregnancy_guide.dart:251 | new: Pregnancy / To do | pregnancyChecklistCompleted
- [ ] Partner read-only checklist | now: screens/pregnancy.dart:257 | new: Pregnancy / To do |
- [ ] 8 questions with answers and "Read source" | now: screens/pregnancy.dart:302, domain/content/pregnancy_guide.dart:364 | new: Pregnancy / To ask |
- [ ] Source links | now: screens/pregnancy.dart:321 | new: Pregnancy / Sources |
- [ ] Footer: dating reference, "not prenatal care" | now: screens/pregnancy.dart:127 | new: Pregnancy / footer |

## Perimenopause (`screens/perimenopause.dart`)

- [ ] Title, close, "Reading your private log" | now: screens/perimenopause.dart:26 | new: Perimenopause |
- [ ] Hero text, "Private on-device summary", "Not a diagnosis" | now: screens/perimenopause.dart:237 | new: Perimenopause / subtitle and footer |
- [ ] Snapshot heading (first check-in / no symptoms / pattern ready) | now: screens/perimenopause.dart:341 | new: Perimenopause / main card |
- [ ] Score out of 100 | now: screens/perimenopause.dart:366 | new: Perimenopause / main card | logs
- [ ] Logged days and coverage % | now: screens/perimenopause.dart:388 | new: same |
- [ ] Trend line (more / less / similar / log 5+ days) | now: screens/perimenopause.dart:192 | new: same |
- [ ] "Start a check-in" / "Update today's check-in" (opens Log) | now: screens/perimenopause.dart:421 | new: Perimenopause / button |
- [ ] Recent symptoms, 28 days, days and latest date (the "›" rows do nothing) | now: screens/perimenopause.dart:61 | new: Perimenopause / What you felt most |
- [ ] Empty "No tracked midlife symptoms" | now: screens/perimenopause.dart:55 | new: same / empty |
- [ ] Symptom domains: share of logged days | now: screens/perimenopause.dart:81 | new: Perimenopause / domains (unclear) |
- [ ] Six 28-day windows chart | now: screens/perimenopause.dart:90 | new: Perimenopause / Days with symptoms |
- [ ] Cycle observations, with "worth discussing" dot | now: screens/perimenopause.dart:114, domain/engine/perimenopause.dart:264 | new: Perimenopause / Your cycles |
- [ ] Empty "No strong cycle marker yet" | now: screens/perimenopause.dart:107 | new: same |
- [ ] Relief notebook: 6 topic chips | now: screens/perimenopause.dart:614, domain/content/perimenopause_relief.dart:41 | new: What can help |
- [ ] Topic card: intro, things to try | now: screens/perimenopause.dart:649 | new: What can help |
- [ ] "Questions for a clinician" (opens) | now: screens/perimenopause.dart:657 | new: To ask your doctor |
- [ ] "Read public-health guidance" link | now: screens/perimenopause.dart:663 | new: What can help |
- [ ] Source links | now: screens/perimenopause.dart:137 | new: Perimenopause / Sources |
- [ ] Method note | now: screens/perimenopause.dart:142 | new: Perimenopause / footer |

## Assistant (`screens/assistant.dart`)

- [ ] Header: close, "Selenya AI", settings button | now: screens/assistant.dart:414, 439 | new: Assistant |
- [ ] "Preparing your private space…" | now: screens/assistant.dart:381 | new: System / Loading |
- [ ] Setup: provider cards Anthropic, OpenAI, OpenRouter | now: screens/assistant.dart:512 | new: Assistant / settings | aiProvider
- [ ] API key field ("Saved securely, enter to replace") | now: screens/assistant.dart:604 | new: Assistant / settings | vault: AI keys
- [ ] Key help text (Anthropic, OpenRouter) | now: screens/assistant.dart:619 | new: Assistant / settings |
- [ ] Model dropdown or text field | now: screens/assistant.dart:628 | new: Assistant / settings | aiModel
- [ ] "Storage: …" text | now: screens/assistant.dart:653 | new: Assistant; hide technical words |
- [ ] "Remove saved credential" | now: screens/assistant.dart:664 | new: Assistant / settings |
- [ ] "Save connection" | now: screens/assistant.dart:518 | new: Assistant / settings | aiProvider, aiModel
- [ ] Messages: wrong key, missing key, subscription token, saved, removed, load/save errors | now: screens/assistant.dart:43, 183, 254 | new: Assistant / errors |
- [ ] Old stored OpenAI key is moved to secure storage on open | now: screens/assistant.dart:156 | new: keep | aiKey
- [ ] "Tracker context" panel with "Nothing shared / N selected" | now: screens/assistant.dart:720 | new: Assistant / What to share |
- [ ] Share switch: Cycle summary | now: screens/assistant.dart:79 | new: same | aiConsent
- [ ] Share switch: Symptoms & mood | now: screens/assistant.dart:84 | new: same | aiConsent
- [ ] Share switch: Fertility & intimacy (sensitive) | now: screens/assistant.dart:89 | new: same | aiConsent
- [ ] Share switch: Private notes (sensitive) | now: screens/assistant.dart:94 | new: same | aiConsent
- [ ] Empty chat: heading and text | now: screens/assistant.dart:995 | new: Assistant / empty |
- [ ] 3 starter questions | now: screens/assistant.dart:100 | new: Assistant / empty |
- [ ] Message bubbles (selectable), "Thinking…" | now: screens/assistant.dart:1145, 1184 | new: Assistant / chat | not stored
- [ ] Urgent reply made on the phone, "no provider request was made" | now: screens/assistant.dart:318, 327 | new: Assistant / keep unchanged |
- [ ] Provider errors, "Something went wrong." | now: screens/assistant.dart:334, data/assistant_client.dart:200 | new: Assistant / errors |
- [ ] Message field and send button | now: screens/assistant.dart:1241, 1257 | new: Assistant |
- [ ] "Educational support only · not diagnosis or emergency care" | now: screens/assistant.dart:1282 | new: Assistant / footer |

## Shared dialogs and pickers (`components/dialogs.dart`, `app_sheet.dart`, `safety_banner.dart`, `health.dart`)

- [ ] Confirm dialog (Cancel, action) | now: components/dialogs.dart:10 | new: shared parts |
- [ ] Message dialog (OK) | now: components/dialogs.dart:45 | new: shared parts |
- [ ] Text/PIN/passphrase prompt dialog (Cancel, action) | now: components/dialogs.dart:65 | new: shared parts |
- [ ] Date picker row with "Choose a date / month" and clear | now: screens/onboarding.dart:2293 | new: shared parts |
- [ ] Bottom sheet with title and close (not used by any screen) | now: components/app_sheet.dart:8 | new: delete |
- [ ] Safety banner | now: components/safety_banner.dart:9 | new: replace with SafetyNotice |
- [ ] Source link and "Read source" link | now: components/health.dart:708, 794 | new: shared parts |
- [ ] Plus/minus open sections | now: components/health.dart:726 | new: replace with rows |

## Routes and taps in the new structure

Taps counted from any tab. "You" is one tap from Summary (two from Calendar or Cycles, via Summary).

| Route | How it is reached now | New taps (3 or fewer) |
|---|---|---|
| `/today` | tab | Summary tab, 0 |
| `/calendar` | tab | Calendar tab, 0 |
| `/cycles` | tab | Cycles tab, 0 |
| `/welcome` | first run, after delete all | automatic |
| `/settings` | Summary gear; pregnancy cards | Summary > You, 1 |
| `/insights` (Learn) | Summary "All articles and assistant" | Summary > Learn, 1; You > Learn, 2 |
| `/article/:slug` | Summary "Read more"; Learn | Summary card, 1; Learn > topic > article, 3 from Summary; featured article 2 |
| `/assistant` | Settings; Learn banner | You > Assistant, 2; Learn > Assistant, 2 |
| `/graphs` | Cycles > Graphs | removed; detail pages from Cycles, 1 to 2 |
| `/cycle-report` | Cycles; What repeats; Summary estimate; Settings | removed; content on Cycles and details, 0 to 2 |
| `/doctor-report` | Cycles; Graphs banner | Cycles > For your doctor, 1; You > For your doctor, 2 |
| `/trackers` | Settings only | You > What you log, 2 |
| `/contraception` | Settings only | You > Medicine, 2 |
| `/ttc` | Summary card; estimate card; Settings (trying goal only) | Summary card, 1; You > Trying, 2 |
| `/pregnancy` | Settings; Summary "What to expect"; reminder tap | Summary, 1; You > Pregnancy, 2 |
| `/perimenopause` | Summary card; Settings (peri goal only) | Summary card, 1; You > Perimenopause, 2 |
| Log (not a route) | tab bar, Summary, Calendar, Perimenopause | 1 from any tab |
| New: Privacy and lock, Reminders, Backup, Partner, Apple Health, App icon, Help | inside Settings | You > page, 2 |
| New: Cycle length, Bleeding, Symptoms, By phase, Temperature, Tests, Completeness | Graphs | Cycles > page, 1 |

Watch: from Calendar, any You page is Summary (1) > You (2) > page (3). A control inside that page is a fourth tap, which is fine only if the page itself counts as the feature.

## Wording to fix

Internal or raw values shown to users
- [ ] ISO date on the Android widget: "Next period estimate · 2027-01-09" | domain/widget_snapshot.dart:95
- [ ] "insufficient-data", "lengthening" style ids for direction, screen and PDF | screens/cycle_report.dart:168, 414; domain/engine/stats.dart:54
- [ ] "somewhat-irregular (range 9d)" in the doctor report | screens/doctor_report.dart:203
- [ ] "Session memory", and storage ids with "hardware protected" | screens/settings.dart:56
- [ ] "memory only until the app closes" / storage ids | screens/assistant.dart:169, 653
- [ ] Error type name or raw error on the startup screen | components/startup_error.dart:138
- [ ] Raw stored ids in read-only day view (flow, discharge, tests) | design/log_screen.dart:1085
- [ ] Raw flow id "heaviest flow clots" | screens/cycle_report.dart:433, 537
- [ ] Raw phase and confidence names in lower case | screens/cycle_report.dart:444, 452; screens/doctor_report.dart:229
- [ ] "OPK: positive" rows | screens/doctor_report.dart:486
- [ ] Bare day digits cut from the ISO date, and month names not in the phone's language | screens/ttc.dart:213, 218
- [ ] English-only month names and US order in the report range | domain/date_range.dart:96 (comment says this is on purpose for doctors; unclear)

OPK and BBT
- [ ] "Positive OPK logs", "BBT and OPK are plotted" | screens/graphs.dart:264, 939
- [ ] "BBT readings", "positive OPK logs" | screens/cycle_report.dart:293, 297, 363, 466, 470
- [ ] "BBT and OPK are observations" | screens/doctor_report.dart:341
- [ ] "BBT · …", "OPK …", "BBT readings · past 30 days" | screens/ttc.dart:114, 121, 127
- [ ] "BBT (°C)" field | design/log_screen.dart:838
- [ ] "BBT, tests, discharge…" | screens/assistant.dart:91
- [ ] "OPK and temperature context", "OPKs can suggest an LH surge" | screens/onboarding_model.dart:53; screens/onboarding.dart:712
- [ ] Engine texts with BBT/OPK/LH (medical meaning, list before changing) | domain/engine/ttc.dart:125, 174, 245, 277; prediction_context.dart:180, 189; limits.dart:10
- [ ] Content titles "BBT looks backward", "An OPK sees an LH rise" | domain/content/ttc_guide.dart:36, 42

Slogans and odd headings
- [ ] "Your body, over time / Your patterns / Look for direction, not perfection" | screens/graphs.dart:63
- [ ] "One cycle at a time", "What shows up most", "Your latest readings" | screens/graphs.dart:124, 162, 228
- [ ] "without judgment", "Three readings unlock the line", "Your rhythm will appear here" | screens/graphs.dart:132, 171, 242
- [ ] "Your cycle, in context." | screens/cycle_report.dart:99
- [ ] "Knowledge for your season / Read, ask, notice / Calm explanations…" | screens/insights.dart:89
- [ ] "Bring the question you keep circling", "Chosen for your focus", "Collection 02" | screens/insights.dart:137, 248
- [ ] "Track what you're on, and since when.", "Regimen history" | screens/contraception.dart:132
- [ ] "Keep only what matters." | screens/trackers.dart:93
- [ ] "Questions that deserve calm answers.", "What is taking shape" | screens/pregnancy.dart:210, 295
- [ ] "Growing steadily, one quiet day at a time." | design/summary_modes.dart:181
- [ ] "Relief notebook", "Six-window view" | screens/perimenopause.dart:87, 606
- [ ] "Private companion", "Private by design" | screens/assistant.dart:425, 986
- [ ] "Quietly on your device", "Your time, your rhythm" | screens/reminder_settings.dart:188, 220
- [ ] "A clearer map of your changing body", "Make this feel like yours", "Build my baseline", "Shape my setup", "Your map", "Ready to notice what changes" | screens/onboarding.dart:293–1225
- [ ] "Android 12 and older" and other technical lines in Privacy | screens/settings.dart:411

Now wrong or out of date
- [ ] "add … your pregnancy dating source in Settings" (must follow the new home) | design/summary_modes.dart:125
- [ ] "Turn them on in Settings": there is no such setting | design/summary_modes.dart:250, 265
- [ ] Consent line says answers are "editable from Settings": there is no profile editor | screens/onboarding.dart:1112
- [ ] "Everything remains editable in Tracker settings": the areas cannot be edited | screens/onboarding.dart:758
- [ ] "Credentials never enter … a backup", "Stored in Keychain or Keystore on native" (developer words) | screens/assistant.dart:653; screens/onboarding.dart:1152

## In the pictures but not in the app

The app has no feature or data for these. Do not add them without a decision.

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

- [ ] Dating source form (dropdown, date, save). Suggest: Pregnancy / Dates; when the goal is set to Pregnancy with no date, open it at once. The Pregnancy page must work with no date.
- [ ] "Private cycle report" PDF has things the doctor report lacks (patterns, flagged safety days, every cycle). Suggest: For your doctor gets a "Full report" switch that keeps the same content.
- [ ] Flagged safety days from the last 90 days. New Cycles does not show them. Suggest: a safety notice at the top of Cycles with the dates.
- [ ] "What repeats" detail and "Why this appeared". Suggest: a "What repeats" page with all patterns; each row opens in place.
- [ ] Symptoms, Symptoms by phase, Temperature, Tests and Completeness have no entry on the new Cycles yet. Suggest: one row or small card each; show them even with no data so the empty text is reachable.
- [ ] Symptom domains and score in Perimenopause are not in the picture. Suggest: keep under "What you felt most", one row that opens a detail page.
- [ ] "Records left behind". Suggest: a notice on You when it exists, opening a page under Backup and export.
- [ ] "Clear imported health data" on Android (imports may have moved from the old app). Suggest: Backup and export, shown only if imported values exist.
- [ ] Apple Health row on Android. Suggest: show on iPhone only.
- [ ] Widget status. Suggest: a line in Help and about.
- [ ] Profile answers from Setup (name, birth year, conditions, areas, goals for sleep and others) cannot be edited after Setup. Not asked for; note only.
- [ ] Partner viewer mode: nothing in this app turns it on, only moved data. No way to leave it except delete all data. Suggest: keep read-only states and say so on You.
- [ ] Ended pregnancy screens exist only in the gallery: the app has no way to record an end. Decide if this stays gallery-only.
- [ ] Support sheet appears on system back, which iPhones do not have. Suggest: keep as is.
- [ ] Two Ko-fi places and a Play Store link (also shown on iPhone). Suggest: keep; review the store link on iPhone.
- [ ] Unused code: `TodayModel.insights`, `estimate` and hero eyebrow texts are not shown anywhere (screens/today_model.dart:222, 292). Suggest: delete with the old styles.
