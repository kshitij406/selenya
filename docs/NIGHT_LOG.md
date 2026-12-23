# Night log, 23 December 2026

Written after each part, so a new session can continue from here.

## Rules for tonight
- Never: open Play Console, publish or upload anything; merge into `main` or `flutter`; force push; delete a branch; remove `app/`; touch `C:\Selenya`; open, copy or move signing files; print secrets; change stored data, encryption, predictions, safety rules or medical wording; weaken a test; delete anything outside `C:\Selenya-design`; change Windows settings; sign up for or buy anything.
- Commit only when tests pass, stage named files only, no attribution lines. Push `design` and `feel` after each part.
- Unclear: choose what is safest and easy to undo, and write it here. The same fix failing three times: log it, leave that part working as before, go on.
- Never wait for GitHub builds. Do not start prompts 6, 7 or 10.
- Emulator: only `emulator-5580`, never `emulator-5554`.

## Order
1. Finish prompt 8b: every remaining screen, one commit each. Then the full update test from the old app on the emulator, and open every rebuilt page there, Pregnancy too.
2. Prompt 9 on a new branch `feel` made from `design`, all of it including step 5, without stopping. Starting haptic values.
3. If there is time: compare every screen with its reference in light, dark and large text, and fix the differences.
4. Also asked for: a check of the app's logic, and research into new features. Reports only; findings in predictions, safety or stored data are written down, not changed.
5. Morning: `git status` clean, Android build, one iPhone build from `feel`, a short report with numbered questions.

## Done
- Prompt 8b: every screen is rebuilt, one commit each, and the old widgets, styles and unused text are removed. Some commits in between may not build alone, because the router is shared. The last one passes.
- Full check of `design`: format, analyze, 5,283 tests passed, 2 skipped (they were skipped before too).
- Update test from the old app on the emulator: varied, version 1, version 2, empty, 5,000 days, unreadable records, and forced stops during the move. All passed, and the log held no private data.
- Every rebuilt page opened on the emulator with moved data by `mobile/tool/walk.dart`, in all four goals and in partner view. No page failed.
- Logic check and feature research. The reports stay on this computer, in `.wt/audit-logic.md` and `.wt/research-features.md`, until the owner has read them.
- Prompt 9 on `feel`: coded and tested, see `docs/DESIGN.md` on that branch.

## Choices
- The work of parallel agents is in `C:\Selenya-design\.wt`, which ignores itself, so it never shows in `git status`.
- Nothing from the logic check was changed, because it is the owner's decision.
- Setup asks only for what the app can do. Text that promised features the app does not have was cut.
- Launch screen stays a plain colour, because Android 12 can only show a centred icon. The opening comes out of that colour.
- If the data is not ready, the opening waits with a quiet breathing ring. A tap skips it.
- No opening after moving old data, after an error, or when a reminder or the widget opened the app.
- Setup and plain colours (after a pregnancy has ended) get a plain fade and no haptics.
- Closing Log with unsaved entries now asks first. It used to throw them away.
- Log is pulled down by its header only, so scrolling cannot close it.
- Calendar has no way to select several days, so that motion was left out.
