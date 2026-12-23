# For a clinician to review before release

Every medical sentence that was added or changed on branch `fixes`. No clinician has seen any of it yet. The sources are linked in
`docs/HEALTH_SOURCES.md`, read on 23 December 2026. Tick a line when it is approved, or write the correction under it.

## Safety check in Log (`mobile/lib/domain/engine/safety.dart`)

These follow the app's existing texts: "Seek emergency care now" (contact local emergency services or go to the nearest emergency
department now) and "Contact a clinician today" (contact your clinician or an urgent-care service today).

- [ ] **Chest pain alone: emergency.** "Chest pain can have a serious cause and needs urgent medical assessment, even when it is the
  only symptom." Source: NHS chest pain. The NHS also says to see a GP for chest pain that comes and goes. The app cannot tell these
  apart, so it takes the careful side.
- [ ] **Trouble breathing alone: emergency.** "Trouble breathing can have a serious cause and needs urgent medical assessment, even
  when it is the only symptom." Source: NHS shortness of breath (999 when severe, 111 otherwise).
- [ ] **Fainting alone, no pregnancy known: today.** "Fainting needs medical advice. Use emergency services if you do not fully recover
  within a few minutes, hurt yourself, have chest pain or trouble breathing, or could be pregnant." Sources: NHS and MedlinePlus
  fainting.
- [ ] **Fainting alone in a possible or confirmed pregnancy: emergency.** "Fainting when you are or may be pregnant needs emergency
  assessment, even without bleeding or pain." Sources: CDC urgent maternal warning signs, MedlinePlus.
- [ ] **Shoulder pain alone in a possible or confirmed pregnancy: today.** "Shoulder pain when you are or may be pregnant needs medical
  advice right away, even without bleeding. Use emergency services if you feel faint or very unwell." Source: NHS ectopic pregnancy.
- [ ] **How long a positive or faint test counts.** It makes a pregnancy "possible" for the safety questions for 42 weeks, unless a negative
  test follows. Bleeding does not end it, because bleeding after a positive test can be a warning sign. The number is our own choice.
- [ ] **Bleeding longer than seven days.** The rule and its text are the app's own, but nothing ever used them. Now the flow entries are
  counted, with up to two days without an entry inside. In a possible or confirmed pregnancy the app shows "Contact a clinician
  today" instead of the appointment.
- [ ] **Pause texts.** "You said that you gave birth recently. Bleeding after a birth is not a period, and cycles can take time to return. Estimates start again after three periods are logged." and "You logged a positive or faint pregnancy test. Estimates start again after a negative test, or after three more periods." The number three is our own choice.
- [ ] **Fertile range.** "These are the most likely days. Ovulation can move, so fertile days may fall anywhere from … to …." and "This date is not one of the six most likely days, but ovulation can move, so it may be fertile too."
- [ ] **Positive ovulation test.** "You logged a positive ovulation test in the last two days. It suggests that ovulation may be near, whatever the calendar says. It does not confirm that ovulation happens." Source: MedlinePlus, LH urine test: ovulation usually follows in 24 to 36 hours, not for everyone.

## Contraception rules (`mobile/lib/domain/contraception.dart`)

The rules are the owner's decision of 23 December 2026. Where no page supports a part, it says so. Please look at those first.

- [ ] **Emergency pill** (“Emergency contraception” ticked in Log): all estimates pause until the next period is logged. "You logged
  emergency contraception. Your next period may come early or late. Take a pregnancy test if you have no normal period within
  3 weeks. Estimates start again when your next period is logged." Source: CDC emergency contraception (cycle "shortened, prolonged,
  or involve irregular bleeding"; test when no withdrawal bleed within 3 weeks). **Not in the source:** the word "normal", so also
  after a lighter or shorter period.
- [ ] **Emergency copper coil:** counts as a copper coil, so estimates go on, with the same sentence about the test in Medicine.
  Sources: NHS emergency contraception (it can stay in as the usual method), NHS IUD (no hormones). **Not in the source:** the
  CDC gives the 3-week test advice only for pills. The NHS advises a test at least 21 days after unprotected sex in general.
- [ ] **Sterilization:** period estimates stay. Fertile days are hidden, and Medicine has a switch to show them. "Fertile days are hidden
  because of sterilization. You can show them in Medicine." Source: NHS female sterilisation ("you'll still have periods").
- [ ] **After an injection ends:** all estimates pause until three periods are logged. "You stopped the injection. Periods and fertility can
  take up to a year to return, but pregnancy is possible before that. Estimates start again after three periods are logged." Source:
  NHS contraceptive injection (up to 1 year for fertility). **Not in the source:** "up to a year" for periods, and that pregnancy is
  possible before that. MedlinePlus says only that periods return "some time after". The number three is the app's own.
- [ ] **Another or unknown method:** all estimates pause. "Selenya does not know which contraception you use, and some methods change
  periods and ovulation. Choose your method in Medicine to see estimates." Based on the rules above, no page of its own.
- [ ] **An old pregnancy date** counts for nothing once the goal is no longer pregnancy, also in the safety questions. A positive test in the
  last 42 weeks still does.

## Assistant (`mobile/lib/domain/assistant_safety.dart`)

The message is checked on the phone. When it matches, nothing is sent and one of these answers shows.

- [ ] **Self-harm, added at the end:** "In the US you can call or text 988 at any time. In the UK you can call Samaritans on 116 123 at any
  time." Sources: NIMH, NHS help for suicidal thoughts.
- [ ] **Heavy bleeding, new:** "Heavy bleeding can need urgent care. Contact local emergency services or go to the nearest emergency
  department now if you soak a pad or tampon every hour for two hours or more, feel dizzy or faint, have chest pain or trouble
  breathing, or could be pregnant. Otherwise contact a clinician today. Do not rely on Selenya to assess an emergency." Source: ACOG
  abnormal uterine bleeding (the app's existing limit).
- [ ] **Which words count.** The list in `mobile/test/fixes/assistant_screen_test.dart` shows what is caught and what is let through. Please
  add phrases that patients use.
