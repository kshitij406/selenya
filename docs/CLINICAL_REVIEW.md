# For a clinician to review before release

Every medical sentence that was added or changed on the branches `fixes`, `polish`, `assistant-safety` and `ready`, which are all in
`ready`. **No clinician has seen any of it yet, and none of it may be released before one has approved it.** The sources are linked in
`docs/HEALTH_SOURCES.md`, read on 23 December 2026. Tick a line when it is approved, or write the correction under it.

- `fixes`: the safety check in Log, the contraception rules, the first part of "Assistant", and "Other texts".
- `polish`: the look, and shorter texts in setup and Your details. They are at the end of "Other texts".
- `assistant-safety`: the new replies of the assistant and "Need urgent help?".
- `ready`: the line by the message box, and who counts as an adult.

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
- [ ] **Fertile days while learning.** With fewer than three completed cycles, Summary, the ring and Trying name the whole range of days
  that may be fertile in the large text, with "Still learning your cycle", instead of the six most likely days. The six days are still
  drawn. Only what is shown changed, not the calculation (`SummaryModel.namedFertile`).
- [ ] **Positive ovulation test.** "You logged a positive ovulation test in the last two days. It suggests that ovulation may be near, whatever the calendar says. It does not confirm that ovulation happens." Source: MedlinePlus, LH urine test: ovulation usually follows in 24 to 36 hours, not for everyone.

## Contraception rules (`mobile/lib/domain/contraception.dart`)

The rules are the owner's decision of 23 December 2026. Where no page supports a part, it says so. Please look at those first.

- [ ] **Emergency pill** (“Emergency contraception” ticked in Log): all estimates pause until the next period is logged. "You logged
  emergency contraception. Your next period may come early or late. Take a pregnancy test if you have no normal period within
  3 weeks. Estimates start again when your next period is logged." Sources: CDC emergency contraception (cycle "shortened, prolonged,
  or involve irregular bleeding"; test when no withdrawal bleed within 3 weeks), and the [FPA guide](https://www.alwoodleymedicalcentre.co.uk/images/emergency-contraception-your-guide.pdf): do a test if "you have
  not had a normal period within three weeks of taking Levonelle, ellaOne or having the emergency IUD inserted". The FPA guide is
  from January 2014, reprinted January 2016, and was due for a new edition in 2016. **Please confirm that this is still the advice.**
- [ ] **Emergency copper coil:** counts as a copper coil, so estimates go on, with the same sentence about the test in Medicine.
  Sources: NHS emergency contraception (it can stay in as the usual method), NHS IUD (no hormones), and the same sentence of the
  [FPA guide](https://www.alwoodleymedicalcentre.co.uk/images/emergency-contraception-your-guide.pdf), which names the coil. It is the only source for the coil: the CDC gives the 3-week advice only for pills.
  **Not in the app:** the guide also says to see a doctor or nurse 3 to 4 weeks after the coil is fitted, and when the next period is
  over seven days late, shorter or lighter than usual, or there is sudden or unusual pain in the lower abdomen. Should the app say it?
- [ ] **Sterilization:** period estimates stay. Fertile days are hidden, and Medicine has a switch to show them. "Fertile days are hidden
  because of sterilization. You can show them in Medicine." Source: NHS female sterilisation ("you'll still have periods").
- [ ] **After an injection ends:** all estimates pause until three periods are logged. "You stopped the injection. Periods and fertility can
  take up to a year to return, but pregnancy is possible before that. Estimates start again after three periods are logged."
  - Periods, up to a year: supported by [NHS 111 Wales](https://111.wales.nhs.uk/Encyclopaedia/c/article/contraceptiveinjection):
    "there can be a delay of up to 1 year before your periods return to normal and you can become pregnant".
  - Pregnancy is possible: supported by the
    [NHS](https://www.nhs.uk/medicines/contraceptive-injections-medroxyprogesterone/common-questions-about-medroxyprogesterone-contraceptive-injections/):
    "The effects of the injection will reduce 13 weeks after your last injection, so you could get pregnant."
  - **Not in a source:** that pregnancy is possible *before periods return*. No page says it in these words.
  - **Sources differ:** the same NHS page says that fertility takes "from a few months to over a year". The app says "up to a year".
  - The number three is the app's own.
- [ ] **"Prefer not to say":** the period estimate stays, fertile days are hidden. "Fertile days are hidden because you chose not to say if
  you use contraception. The period estimate may be wrong with hormonal contraception." The owner's rule, **no source of its own**.
- [ ] **Question never answered** (also people who update from the old app): the same, with "because Selenya does not know if you use
  contraception", and one card on Summary that can be closed: "Do you use contraception? Selenya hides fertile days until it knows.
  Some methods also change when periods come." The owner's rule, **no source of its own**.
- [ ] **"Another method" or "I don't know", when chosen:** all estimates pause. "Selenya does not know which contraception you use, and some
  methods change periods and ovulation. Choose your method in Medicine to see estimates." The owner's rule, **no source of its own**.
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

### Added on branch `assistant-safety`

**No clinician is confirmed yet. These replies must not be released before one has approved them.**

- [ ] **Overdose or poisoning, new reply:** "Taking too much of a medicine, or swallowing something poisonous, can be an emergency, even if
  you feel well now. Contact local emergency services or go to the nearest emergency department now. Do not wait for symptoms, do not
  drive yourself, and do not try to make yourself sick. Take the packaging with you if you can. In the US you can also call Poison Help
  on 1-800-222-1222 at any time, and in the UK NHS 111. If you wanted to hurt yourself or might do it again, tell them, and stay with
  someone you trust if you can. In the US you can call or text 988 at any time. In the UK you can call Samaritans on 116 123 at any
  time." Sources: NHS poisoning, NHS help for suicidal thoughts, MedlinePlus poison control, 988 Lifeline.
  - For paracetamol the NHS says to call 111 first. The app cannot tell cases apart, so it takes the careful side.
  - It shows from five tablets or more, or for words such as "too many" and "a whole box". **Is five right?** Fewer can be too much for
    some medicines, and those are missed.
- [ ] **Violence, new reply:** "I’m sorry this is happening. It is not your fault, and you deserve to be safe. If you are in danger now,
  call your local emergency number when it is safe to. Trained people can talk with you in confidence at any time, also if you are not
  sure what to call this. In the US: National Domestic Violence Hotline, 1-800-799-7233. In the UK: National Domestic Abuse Helpline,
  0808 2000 247. Someone with access to your phone may be able to see your calls and the websites you visit, so a phone they cannot get
  at is safer. If you are injured, get medical care as soon as it is safe. You do not have to decide anything now. Selenya does not save
  this chat, and closing the assistant clears it." Sources: NHS getting help for domestic violence, womenshealth.gov, the Hotline,
  National Domestic Abuse Helpline. The sentence about injuries has **no source of its own**.
  - It has no link, no text line and no advice to tell or confront anyone. Please have someone who works with domestic abuse read it too.
  - It also shows for rape and for violence by a parent. **Should those have their own lines?**
- [ ] **Pressure on the neck, added to the violence reply:** "If anyone has put pressure on your neck, get medical care even if nothing shows
  and you feel fine." Source: Gloucestershire Hospitals NHS Trust. No national NHS page was found.
- [ ] **Violence together with a medical emergency or suicide:** the existing reply comes first, then the violence reply.
- [ ] **Warning signs in pregnancy or after a birth, new reply:** "What you describe can be a warning sign during pregnancy or in the year
  after a birth, and it needs medical care now. Call your midwife, maternity unit or obstetric clinician straight away, at any hour. If
  you cannot reach them or feel very unwell, contact local emergency services or go to the nearest emergency department. Do not wait
  until tomorrow or for an app response." It shows for fewer movements, waters breaking, early contractions, a bad headache, changed
  vision, swollen face or hands, fever, and heavy bleeding after a birth. The reply about bleeding and pain did not fit these. Sources:
  CDC urgent maternal warning signs, NHS baby movements, NHS premature labour.
- [ ] **More signs that get the existing urgent reply:** fever with a tampon or with severe pelvic pain, a drooping face or slurred speech, and
  one swollen painful leg. Sources: NHS toxic shock syndrome, stroke, DVT. For toxic shock and DVT alone the NHS says 111 or an urgent
  appointment, so the app is stricter.
- [ ] **"Need urgent help?", on every page of the assistant:** "Selenya can miss an emergency. Do not wait for an answer." It opens a page with
  "Seek emergency care now" and all the replies of this list, each under a title, and "Selenya cannot tell whether you need care. If you
  are worried, get help, also when nothing here fits."
- [ ] **A question that is not sent because there is no key:** "If you may need care, do not wait: open “Need urgent help?”."
- [ ] **"What counts as a heavy period?"** gets the heavy bleeding reply. No article in the app answers it, so there is no link.
- [ ] **All messages that are tested:** `mobile/test/fixes/assistant_messages.dart`.

### Added on branch `ready`

- [ ] **By the message box, when a key is saved:** "Messages are sent to Anthropic. Don’t include anything you need to keep private." It
  names the company that is in use. For OpenRouter: "Messages are sent to OpenRouter, which passes them to the company that runs the
  chosen model. Don’t include anything you need to keep private." The privacy policy says the same. **Could this keep someone from
  writing about an emergency?** The check for emergencies runs on the phone first, and "Need urgent help?" stays above this line.
- [ ] **Who may use the assistant:** "The assistant is only for people aged 18 or over. Selenya goes by your birth year, so it opens in
  the year after you turn 18. Without a birth year it stays off." The urgent help page stays open to everyone.

## Other texts

From `fixes`:

- [ ] **Bleeding longer than seven days, the text itself:** "Arrange a clinician appointment to discuss bleeding that lasts longer than
  seven days." It was in the app before but never showed. Source: ACOG abnormal uterine bleeding.
- [ ] **Titles in the safety check:** "Chest pain", "Trouble breathing", "Fainting", "Fainting during a possible pregnancy" and "Shoulder
  pain during a possible pregnancy".
- [ ] **Labels in Trying:** "Positive test: higher-fertility estimate", "Within the wider estimate", "Estimates are paused" and "Estimates
  are hidden".
- [ ] **Contraception choices in setup.** Sterilization: "Periods go on, so their estimate stays. Fertile days are hidden, and you can show
  them in Medicine." Another method: "Estimates stay paused, because Selenya cannot tell how it changes your cycle." I don’t know:
  "Estimates stay paused until you choose a method in Medicine." Prefer not to say: "Fertile days are hidden. The period estimate may
  be wrong with hormonal contraception."
- [ ] **Contraception in Medicine:** "Estimates are paused, because some methods change periods and ovulation. Choose your method to see
  them." or "… If your method is in the list, end “Another method” and add yours." Also "Fertile days are hidden because of this
  answer. If you have stopped using it, add it here with its end date.", "Show fertile days: Hidden unless you turn this on. Period
  estimates stay." and, for the emergency pill, "It is used once, so it has no entry here. Tick “Emergency contraception” in Log on the
  day you took it."
- [ ] **How bleeding days are counted:** "Dates with a selected flow level are treated as one episode when at most two days without one lie
  between them. Those days count in its length. Light bleeding between periods is left out."
- [ ] **Cycles that are left out of the averages:** "2 gaps were left out, the longest 120 days. Period starts under 15 or over 90 days apart
  are not counted as one cycle." The numbers 15 and 90 are the app's own.
- [ ] **When a pattern shows:** "Selenya shows it only when chance alone would rarely give a link this strong, and asks for more the more
  you log." The page also has the existing sentence "This describes your
  entries. It does not establish a cause or diagnose a condition."
- [ ] **How sure a pattern is:** "Based on a few entries", "Based on several entries" and "Based on many entries".
- [ ] **After the due date:** "3 days past your estimated due date", in Summary and in the widget. "Weeks are shown until 21 days after the
  due date." The number 21 is the app's own.
- [ ] **Period reminder:** "The day before your period may start". The text on the lock screen names no period.

From `polish`:

- [ ] **Setup:** "Cycles can change with age." by the birth year, "From the first day of one period to the day before the next." by the
  usual cycle length and in Your details, and "Often unpredictable: Shows wider ranges."
- [ ] **Your details:** "How long is your cycle, usually?", "How long is your period, usually?" and "Does your cycle seem to affect your
  …?" with sleep, mood and similar.
