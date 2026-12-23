# Fix log

Work on branch `fixes`, made from `feel` on 23 December 2026. A read-only check found 25 problems in the logic, most of them
taken over from the original app. This file says what is done, so another session can continue. The list itself, with what is
still open, stays on the owner's computer (`C:\Selenya-design\.wt\audit-logic.md`), because this repository is public.

## Rules
- One commit per problem, each with a test in `mobile/test/fixes` that failed before the fix.
- The tests in `test/domain` replay answers recorded from the original app. Where a fix changes an answer on purpose, the test
  works out the new answer from the recorded one and checks that. No recorded case is left out.
- Never: change stored data or encryption, merge, force push, touch `C:\Selenya`, open signing files, or use a store.
- Every new or changed medical sentence is in `docs/CLINICAL_REVIEW.md`, its source in `docs/HEALTH_SOURCES.md`.
- Emulator: `emulator-5580` only.

## Start
- `feel` at b67dcf1: format and analysis clean, 5,318 tests passed, 2 skipped (they were skipped before too).

## End
- 23 December 2026: analysis and format clean, 5,411 tests passed, the same 2 skipped, in one run.
- Second round, same day: analysis clean, 5,450 tests passed, the same 2 skipped. The update from the old app kept every record. The
  page walk opened 54 views, then Summary, Calendar and Cycles in light and dark with an ordinary cycle.
- Third round, same day: analysis clean, 5,477 tests passed, the same 2 skipped. Updates from the old app, from the old app through
  the build of the second round, and with the contraception question never answered kept every record. The page walk had no errors.

## Fixed
| Problem | What changed |
|---|---|
| 8. Warning signs ticked alone | Chest pain and trouble breathing: emergency. Fainting: care today, and an emergency when a pregnancy is possible. Shoulder pain in a possible pregnancy: care today. A ticked answer without a rule now gets the "no rule matched" text instead of silence. |
| 9. Assistant's emergency check | Covers suicide, self-harm, chest pain, trouble breathing, fainting, heavy bleeding and pregnancy signs, with plurals, one or two wrong letters, curly apostrophes and everyday phrases. An earlier mention of a pregnancy counts. A stopped message is also kept out of later requests. |
| 7. Positive test forgotten | A positive or faint test keeps the pregnancy questions and rules for 42 weeks, or until a negative test. The day's safety check is worked out in one place, `domain/engine/day_safety.dart`. |
| 11. Reports without the pregnancy status | Cycles, the cycle report and its PDF use the same check, with the status of each day. |
| 12. Long bleeding never mentioned | The length of the current bleeding is passed to the rules, on every screen and in the reports. |
| 2, 3, 4. Different forecasts on different screens | One cause, so one commit. `domain/engine/forecast.dart` is the only forecast. Summary, Calendar, widget, Trying, the doctor summary and the assistant use it, with the same limits. `predict` in `cycle.dart` stays only as the tested reference of the original. |
| 1. Contraception added later ignored | A dated entry for a hormonal method hides fertile days from its first to its last day, on every screen. With several methods one hormonal method is enough. Medicine says so when the answer from setup is what hides them. |
| 24. Usual cycle over 60 days | Up to 90 days it is used as entered. Above that there is no estimate, because the app counts a longer gap as missing data, not as a cycle. |
| 25. Widget says "Period" without bleeding | "Period" shows only while the bleeding of this cycle is logged. The widget also gets the text of the next 14 days, so it does not keep an old day. After that it asks to open the app. |
| 23. Period on a coming day | Such a day counts nowhere, and the calendar no longer offers it. One already logged can still be removed. |
| 15. Recent birth or positive test | All estimates pause, with the reason on Summary and Trying. A negative test or three later periods end it. |
| 5. A day apart starts a "new period" | One or two days without an entry no longer split a period. Light bleeding within 14 days after a period start does not begin a new cycle. Heavier bleeding does, and so does a start marked by Apple Health. |
| 6. A pregnancy or a break counted as one long cycle | Averages, range, regularity and trends leave out gaps under 15 and over 90 days, on every page and in the reports. The reports say how many were left out and how long the longest was. |
| 16. Assistant got data without a tick | Symptoms take only sleep, medicine and relief along. Contraception goes with the fertility tick. Appointments and the prenatal vitamin are never sent. Hidden estimates are not sent (since the shared forecast). The page says what each tick sends. |
| 13, 14. Fertile days too exact, positive ovulation test ignored | Six days stay drawn as the most likely ones. Summary, Calendar and Trying also give the whole range in words, from the same margin as the period estimate. A positive test of the last two days decides the headline on Trying. One commit, because both change the same guide. |
| 17. Reminders stopped after 10 to 30 days | A daily or weekly reminder is now one repeating reminder of the phone. It goes on when the app stays closed, after a restart, and when clocks change. Snoozes stay single. |
| New: period reminder | Off until someone turns it on. It rings once, the day before the earliest day of the estimate, and moves when the estimate does. No estimate means no reminder. Its lock screen text is the neutral one of the other reminders. |
| 18. Reminder time inside quiet hours | The Reminders page says beside it when the reminder really arrives, for every reminder. |
| 19. Import replaced newer days | Every import and restore first says how many days it adds and replaces, and offers to stop. Nothing is written before the yes. How a day is merged is unchanged and is a question. |
| 20. Damaged date broke Summary | Import refuses days that do not exist and unusable pregnancy dates. One that is already stored reads as no date and stays stored. |
| 22. "0 days left" after the due date | Summary, Pregnancy and the widget count the days past it. The pages say when the weeks stop. |
| 10. Patterns found in chance | A pattern shows only when chance alone would rarely give it, stricter with more symptoms. In 300 made-up people without any link, fewer than 1 in 10 now see one (96 in 100 before). The label says how many entries it rests on. |
| New: lock page | Setting a PIN first shows that it cannot be recovered. "Can't unlock?" explains fingerprint or Face ID and how to erase and restore. Erasing needs two more confirmations. The keypad no longer sticks when storage fails, and a clock set back no longer makes the wait longer. |
| New: leaving partner view | Partner sharing offers "Stop viewing". If everything on the phone is the partner's, it empties the phone after a second yes. Otherwise it only ends the view. Nothing is sent to a server either way. |
| 21. Closing Log lost entries | Already fixed on `feel`. `test/app/motion_test.dart` checks the question on each way out, the Back button too. |
| New: store text | The draft says that Selenya is not a medical device, does not diagnose, treat, cure, or prevent any medical condition, and tells people to ask a health professional. |
| Second round: contraception | Rules for the emergency pill, the emergency coil, sterilization, a stopped injection and unlisted or unknown methods. The words and sources are in `CLINICAL_REVIEW.md`. |
| Second round: import | Asks "Keep mine" or "Replace with the file". Saves an encrypted copy first, and "Undo the last import" brings it back. |
| Second round: widget and PIN | With a PIN the widget says only "Open Selenya", from the moment the PIN is set. |
| Second round: PIN wait | Counted from when the phone was switched on, so changing its clock does nothing. |
| Second round: weeks | Start on the day of the phone's region, in Summary, Calendar and the date pickers. |
| Second round: old pregnancy date | Ignored while the goal is not pregnancy. It stays stored. |
| Second round: proof | `test/fixes/old_code_test.dart` also runs on b67dcf1, where every check for 1, 10, 13, 22 and 25 fails and the control passes. |
| Second round: due date | The sentence without a source is gone. |
| Third round: date of change | A day has an optional `updatedAt` inside its encrypted record, set when the person changes that day in Log, with the period button or in setup. Old days have none. An import takes the newer day only when both have one. |
| Third round: deleted days | Their dates are kept, encrypted and on this phone only (`deletedDays`). An import asks before it brings one back. Apple Health leaves them out and says how many. |
| Third round: no answer about contraception | Before, both estimates were paused after an update. Now, as with "Prefer not to say", the period estimate stays and fertile days are hidden, with the reason. Summary asks once, in a card that can be closed. A chosen "Another method" or the new "I don't know" pauses both. |

## Choices
- "Fainting" was only asked during a pregnancy. Everyone is asked now. It is stored under its old name (`pregnancyFainting`), so the
  stored format is unchanged.
- Fainting outside pregnancy is "contact a clinician today", not an emergency: the NHS says to see a GP, and lists when to call an
  ambulance. The text lists those signs.
- The assistant stops every message about heavy bleeding or heavy periods, also general questions. A false alarm was preferred to a
  miss. "Faint line" on a test and "go on the pill" are let through.
- 42 weeks is the longest a pregnancy lasts. A shorter time could miss a warning, and a negative test ends it at any moment.
- Notes that the user chose to share are not checked, only what is typed in the chat.
- The forecast of Summary was kept as the shared one. It uses the middle value of the cycle lengths, leaves out breaks, and already had the limits for hormonal methods and pregnancy.
- The answer from setup has no dates. It keeps counting until an entry for the same method has started; from then on the dates decide. An entry for another method does not cancel it.
- Which methods are hormonal is the list setup already used. Emergency contraception, "other", "unknown" and the time after an injection ends have no rule. They are listed for the owner.
- After a birth, periods count from the day the setup answer was saved, because the app does not know the date of the birth. Three starts mean two whole cycles.
- 5 and 6 are one commit, because both change what counts as a cycle in the same statistics. The limits 15 and 90 are the ones the forecast already used.
- The length of a period now runs from its first to its last logged day, so a missed day inside it counts.
- The observation about a gap of 60 days or more on the Perimenopause page still looks at every gap, because a long gap is what it is about.
- The petals still show six fertile days. Filling the whole range would mark most of a cycle and hide what is most likely.
- "Done" and "Snooze" on a repeating reminder count for its latest turn, because the phone does not say which day it was for.
- The period reminder adds one entry to the reminder list in the settings record. An older version of the app ignores it. Its date is never stored.
- Patterns: the limit is 5 in 100 for all cards of one person together. Days in a row are counted as separate days, so a symptom that lasts several days can still look stronger than it is.
- Erasing from the lock page deletes only what is on the phone. "Delete all data" in Privacy also deletes the cloud backup, which would destroy the copy someone locked out needs.
- Someone who holds the locked phone can erase the app. They could already do that by uninstalling it, and they never see any data.
- The old app mixed the partner's days with the user's own and did not note which is which. So Selenya asks, and deletes nothing when the answer is "yes" or "not sure".
- "Pregnancy ended" was taken out of this release. The unfinished work is on the branch `pregnancy-ended`, see `docs/PREGNANCY_ENDED.md` there.
- The emergency pill is the existing "Emergency contraception" tick in Log. A coil entered within a week of it means that the coil was
  the emergency method, and nothing pauses.
- "Prefer not to say" is not "unknown". Its estimates stay as they were.
- Someone who came from an old version without ever being asked has "unknown", so their estimates pause until they answer. Summary has a
  button that leads there.
- The app stores no date of change on a logged day, so "newer" can only be decided for contraception entries and the setup answers.
  Logged days always stay. Adding such a date would change the stored format, so it is a question.
- With "Keep mine", settings that repeat a setup answer follow the setup answers, so the two cannot disagree.
- The last three copies from before an import are kept, encrypted, only on this phone, and in no export or backup.
- After a restart of the phone the PIN wait starts again, because nothing on the phone can tell how long it was off.
- A phone that was updated keeps its old widget text until Selenya is opened once.
- "I don't know" is stored as `not-sure`, because the original stores `unknown` for a question that was never answered.
- An entry in Medicine for a method in use answers the question, also when setup was skipped. An entry that ended does not.
- Days deleted before this version left no trace, so an import still counts them as new. The first question of an import gives that number.
- An import asks about deleted days with either choice, also with "Replace with the file" and on a phone without any days.
- Deleting everything also forgets the deleted days, so a backup can then be restored without that question.
- A day saved in Log without a change keeps its old date, or none.

## Branch `assistant-safety`, made from `fixes` at 8aee9dd
- The safety check of the assistant knows more emergencies, has its own replies for overdose, violence and pregnancy warning signs, and
  works without a key. "I took a whole bottle of pills" now gets the overdose reply, which also names the suicide lines.
- The messages it was tried with are all tests now.
- The assistant is off under 18 and without a known age. A birth year does not say if someone has had their birthday, so it opens in
  the year after they turn 18. It is also off on a phone with a partner's data, because the original app stored the partner's birth
  year over the own one.
- "Need urgent help?" is on every page of the assistant and opens the app's emergency advice without a key, a connection or a known age.
  With large text or an open keyboard only its title shows, so that it always fits.
- What is typed is kept only while the assistant is open. The keyboard is asked not to learn from it, and the pages stay out of the
  app switcher, on Android 12 and older also out of screenshots.
- No clinician has approved the new replies. See `CLINICAL_REVIEW.md`.

## Branch `ready`, `polish` at ba61473 joined with `assistant-safety` at 2615b7a
- The assistant has the look of `polish` and all the behaviour of `assistant-safety`. Its safety check is the same file, byte for byte.
- Setup called someone an adult from the year they turn 18, the assistant only from the year after. Both now use `domain/age.dart` and
  wait for the year after. The oldest age is 120 in both. Setup had 100.
- The wheel for the birth year starts on "Choose a year". Before, "Continue" accepted an adult year that nobody had chosen. In Your
  details, "Save" did the same when no year was stored.
- Erasing from the lock page: "Erase everything now" lay partly where "Continue to erase" had been, on most phone widths. Now "Keep my
  data" is there, so a double tap never erases.
- Titles, text and buttons are a little smaller, so that the app does not feel zoomed in (`DESIGN.md`).
- Who starts now must be certainly 13: this year minus the birth year is 14 or more. A phone that is set up keeps its saved year, and
  "Save" on that year writes nothing. A newly chosen year follows the new rule.
- The year of birth can also be typed, with "Type the year" under the wheel, in setup and in Your details. The age rule and its
  messages are the same as on the wheel (`domain/age.dart`).
- The welcome page shows the ring with made-up days, marked "Example". It plays once in 4 seconds, saves nothing and does not vibrate.
  It takes only the height that consent and the button leave, and is left out with large text (`setup/example.dart`).
- With a saved key, the message box names the company that gets the messages. For OpenRouter it also says that they are passed on.
