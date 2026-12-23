# Pregnancy ended (unfinished)

Not in the coming release. `pregnancyEndReviewed` in
`mobile/lib/domain/pregnancy_end.dart` keeps it switched off in every build. It
must stay off until a clinician has reviewed it and the owner has confirmed that.

## Works
- Four answers, all weeks, dates and reminders stop at once, medication and
  contraception reminders stay, undo, support links, predictions only when turned
  on, pregnancy safety questions for one year in neutral words, a doctor summary
  without averages unless asked for, export and import.

## The test that hung
- `mobile/test/fixes/pregnancy_end_test.dart`, "a mistake can be undone completely".
- Cause: saving takes many encrypted steps in one transaction. The test's clock
  stopped before they were done, so the next read waited for the locked database
  for ever. The app itself was not the cause.
- Change: the test now waits until the page has closed (`until`). After that 14
  tests passed and one failed, because it expected a word once that is there
  twice. That expectation is corrected, but **the file was not run again**.
- While it hung, stopping the command left its child processes running. They have
  to be stopped as well.

## Still to do
- Run that test file and then the full suite. The suite has never passed on this
  branch.
- Add the new sentences in `safety.dart`, `summary_modes.dart` and
  `pregnancy_end.dart` to `CLINICAL_REVIEW.md`: the one-year period, long bleeding
  after a pregnancy, predictions only after three periods, and whether to ask
  about fever and bad-smelling discharge.
- Look at both pages on a phone, with large text and a screen reader.
