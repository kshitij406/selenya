# Design

Read this before any UI work. The shared parts are in `mobile/lib/ui/design/`. To see them all with made-up data:
`flutter run -t lib/gallery_main.dart` (development only, the app never imports it).
Older screens read the same colours from `lib/ui/theme.dart`. Move them to the shared parts when you rebuild them.

## Principles
Every screen is checked against these in `docs/SCREENS.md`.
1. **One screen, one job.** If you cannot say the job in six words, split or cut the screen.
2. **Answer first.** The thing she opened the app for is visible within a second, without scrolling.
3. **Say it once.** No fact, button or question appears twice on a screen.
4. **Show, then explain.** A picture or number first. Words sit behind a tap, except urgent safety text.
5. **Never claim more than we know.** Solid is logged, hollow is estimated, and a wide range looks wide.
6. **Everything touched answers.** Each touch gets movement, and a feeling where the haptics table gives one.
7. **Motion has a reason.** It shows where something came from, what changed, or that it worked. If it does none of these, remove it.
8. **One system.** Every space, size, corner, spring and feeling comes from the shared values.
9. **Calm by default.** Colour is for health meaning and the main button. Hard moments get the plain look.
10. **Private without effort.** Nothing personal shows before unlocking, in a notification or in the app switcher.

When unsure whether to keep something, remove it from the screen and make it reachable in one tap.

**Even on both sides.** The left and right margins are equal, a card has the same padding on all four sides, grids and rows of
chips fill their width, and what stands in the middle is exactly in the middle. Text still starts at the left.

## Idea
As clear and familiar as Apple Health, with Selenya's own shape, colours and icons. People open the app in pain, worried
or half asleep: clarity comes before decoration.

One shape carries the app, the **petal**: a rounded capsule for one day or one amount.
- **Solid = logged.** Fill height shows how much, from the inner end outwards or from the bottom up.
- **Ribbed or outlined = estimate.** Ribbed glass on the ring, a tinted capsule with a coloured outline at small sizes.
- An estimate never looks solid and a logged fact never looks ribbed. `DayMark` has no way to say otherwise: use it.
- Colour is never the only signal. Add a word, an icon, or the solid and outlined difference.
- An estimate is a range and says "estimate" or "may". Never a safe day, never a diagnosis.

## Colours (`Palette.of(context)`)
| Role | Name | Light | Dark |
|---|---|---|---|
| Page | `page` | #F5F1F3 | #0B0709 |
| Fade at the top, 300 high | `fade` | #FFD5DC | #4A0F20 |
| Card | `card` | #FFFFFF | #1F181C |
| Groove, unselected | `inset` | #F3EDF0 | #2F252B |
| Text / secondary | `ink` / `soft` | #20121A / #69595F | #FFF5F8 / #B3A2AB |
| Ordinary day / divider | `idle` / `line` | #D9CED4 / #E9E1E5 | #55474F / #372C32 |
| Period fill / text / tint | `period` | #D9143F / #C20F36 / #FDE4E9 | #FF4468 / #FF7590 / #48161F |
| Fertile fill / text / tint | `fertile` | #7557E8 / #6243D6 / #ECE7FF | #A48DFF / #B8A6FF / #2F2650 |
| Body fill / text / tint | `body` | #F07C12 / #AD5000 / #FFEEDD | #FF9B3D / #FFB069 / #48290F |
| Mood fill / text / tint | `mood` | #1784D8 / #0B66AE / #E0F1FF | #4FB3FF / #7CC6FF / #10344F |

- Each tone has one job. Words and icons use `text` on a card or tint, and `onFill` on a fill, never `fill` as text.
- Errors use an icon and words. Follow the system's light or dark setting, with a manual choice.
- After a pregnancy ends, wrap every page and Log in `PlainLook`: neutral tones, simple choices, bleeding stays solid with
  its word, no ring, liquid, estimates, averages or patterns. Say "loss" only to someone who chose it. Safety: no motion.
- The printed doctor summary stays black on white.

## Type (`TypeScale`)
System font on iPhone, Inter on Android. Numbers: SF Pro Rounded on iPhone, Nunito on Android, digits of equal width.
Each style says its own letter spacing: Apple's published values on iPhone, none for Inter. Without it Flutter sets iPhone text
too wide. Titles are two of Apple's steps below the usual size and text one, so that the app does not feel zoomed in.
The phone's own text size still applies.

| `largeTitle` | `title` | `section` | `cardTitle` | `heading` | `body` | `small` | `caption` | `tiny` | `number(size)` |
|---|---|---|---|---|---|---|---|---|---|
| 32/39 bold | 26/32 bold | 20/25 bold | 18/23 semibold | 16/21 semibold | 16/21 | 14/19 | 13/18 | 12/16 | 12 17 20 22 28 34 44 |

## Space (`Space`) and corners (`Corner`)
Only 4, 8, 12, 16, 24, 32 and 48. `test/screens/shared_values_test.dart` finds any other number in the screens.
- 16 from the screen edge, 16 inside a card on all sides, 12 between cards, 32 between groups.
- Rows: icon circle 36, 12 to the text, 4 from title to text.
- Main button 52 high, small button 44. Touch targets 48 on Android and 44 on iPhone (`Tappable`).
- Corners: card 24, a control inside a card 12, buttons and chips fully round. No border, no shadow.

## Parts
- `DesignPage`, `PageHeader`, `SectionTitle`, `DesignCard` (icon and heading in the tone's colour), `CardPair`, `BigNumber`,
  `LoggedTag`.
- `CycleRing` with `RingCentre`: one petal per day, made for 20 to 60 days. If the length is not known, pass only the known
  days and more `slots`: the rest of the groove stays empty. Never invent petals:
  `SummaryModel.drawsEstimates` is false when an estimate ends past day 60, and its range is then given in words.
- `DayCapsule`: calendar, week strip, history rows, legends. `AmountPetal`: flow. `StrengthPetal`: symptoms. `FaceChoice`:
  moods. Lay them out with `ChoiceGrid`, which uses fewer columns for large text.
- A symptom logged without a strength is `Strength.unrated`: tinted petal, no outline, a solid dot at the bottom, "Logged".
  Outlines and hollow petals mean estimates. Never guess a strength. Clots is an `AmountPetal` with an icon and no level.
- `ChoicePill`: other options, wrapped. `CardRow`: a line that opens something. `NoticeCard`: late, start and safety notes.
- `Info` behind an `InfoButton`: anything longer than a title and two lines. `SectionTitle.explained` and `DesignCard(info:)` place it.
- `NumberWheel`: every number that is chosen. `ChipFlow`: chips in rows that end at both sides. `SoftEdges`: the fade at the top and bottom.
- `PillButton`, `RoundButton`, `LiquidButton` (Log period), `FloatingTabBar` (`blur: false` where blur drops frames).
- `SafetyCheck`: one row under the date in Log, above Flow. It opens the questions in place, self-harm first, and by itself
  for heavy flow, clots, a ticked answer or `strongPains`, once per logged day. The owner of `LogScreen` keeps which days.
  Closing goes back to the same place. A `SafetyNotice` goes above everything. Never move it lower.
- `SubScreen`: every page over the tabs, with the round back button and large title. `RowsCard` with `CardRow`, `SwitchRow`,
  `PetalRow` (on, sent or done) and `TextRow`: settings and lists. `DarkCard`: one per page at most. `GlyphChoice`: the goal.
- `StrengthSlider`: how strong the symptom touched last is. `WeekOrMonth`: the week over the ring, which opens into its month.
- `MonthPicker`, `FitWords`: they fit a small phone with very large text. `LineChart(read:)`: a line that can be read.
- Chosen numbers use the wheel. Measured ones (weight, temperature, steps, a renewal in days) are typed, as their range is too long.
- An icon in lines can be chosen, a solid one is chosen.
- `Segments`: two to four views of the same thing. `PetalChart` with `BandLegend`: amounts side by side, tap for one.
  `WeekRing`: 40 weeks. `showNote`: says what a button did. `test/support/contrast.dart` finds text that cannot be read.
- `summary_modes.dart`: Summary for pregnancy (`WeekBar`), trying, perimenopause, a partner's phone, an ended pregnancy.

## Later
Store clots, spotting and "no bleeding" as separate optional fields, so that one never erases another. Today clots is a flow
level and spotting a kind of discharge, and both replace the answer before them.

## Icons (`Glyphs`)
Solid shape, one detail cut out, round corners, 24 grid, cut lines 2 wide, readable at 20 px. Controls are round strokes. The
cut shows what is behind the icon. `Glyphs.symptoms` and `Glyphs.moods` go by the stored names. No emoji, no stock icons,
nothing copied from other apps.

## Motion (`Motion`)
Springs, given by how long they seem to take and how far they go past the end. Nothing else sets its own time.

| `press` | `quick` | `standard` | `lively` | fade |
|---|---|---|---|---|
| 150 ms, to 97% | 250 ms: chips, switches | 350 ms: pages, sheets, cards | 450 ms, bounce 0.2: the ring and a logged period only | 150 ms |

- `GrowRoute` and `GrowPage`: a page grows out of what was tapped (`TapSource`, set by `Tappable`) and goes back into it. Without
  a tap, and during the system's back gesture, the platform's own movement stays.
- `SheetRoute` with `SheetHandle`: Log stands at 62% or full height. It follows the finger, goes on with its speed and closes with a
  flick down. A tap beside its buttons, reading on or the keyboard changes the height. Open safety questions, a result, large text
  and a small phone always get the full height. The plus of its button turns into the close button. `PullDown`: a small sheet.
- `Arrive`: parts rise 12 and fade in, 30 ms apart, all within 300 ms, after the opening. `ArriveOnce`, or `DesignPage(tab:)`: the same
  the first time a tab is opened.
- `RollingText`: digits roll to their new value. `CardRow(rolls: true)`: an estimate that a log has changed.
- `FillFromBottom`: a calendar day. The ring fills a petal from its inner end outwards. `GrowOnce`: bars, once per session.
- `Closing` and `ClosingRows`: a deleted row closes up, and Undo brings it back to its place. `DrawnTick`: a tick draws itself.
- `Bounce`: a chosen face, a PIN dot. `CrossFade`: the ring's words, an icon that turns from lines to solid.

Every drag has a tap that does the same: `CycleRing`, `WeekStrip`, `WeekOrMonth` with `PullToMonth`, `MarkByDragging`,
`StrengthSlider`, `ChartDrag`, `SheetHandle`, `NumberWheel`. All can be caught while they move, and nothing waits for a movement.

Nothing loops while idle. Every duration goes through `Motion.of`, which is zero with reduced motion. Save first, then animate.

## Haptics (`Haptics`)
Named by meaning, one meaning each. Screens never call a platform haptic. The shared parts already play theirs, so do not add a
second one. Pass the `context`: `Quiet` (safety questions) is silent, and after a loss every effect is a light tick. The stronger
effect wins. Ticks are 40 ms apart at least, and lighter when they come fast. The Feel lab has a slider for each.

| Effect | When |
|---|---|
| `tick` | A value of a wheel, a day, a petal of a chart, a stop of a slider, a choice made, another tab. Saving a hard day in Log |
| `edge` | The ring passes today or the first day of a period |
| `press` | A finger goes down on a main button |
| `empty`, `soft` | A choice taken back, a sheet or month that comes to rest, Log saved |
| `periodLogged` | A period is logged, with the liquid |
| `saved` | Setup finished, a backup made, an import done. Nothing else |
| `warning` | Before deleting |
| `wrongPin`, `error` | A wrong PIN, something failed |

| Effect | iPhone: intensity, sharpness | Android |
|---|---|---|
| `tick` | 0.35, 0.7 | LOW_TICK 0.4 |
| `edge` | 0.6, 0.5 | TICK 0.8 |
| `press` | 0.4, 0.5 | TICK 0.5 |
| `empty` | 0.3, 0.2 | LOW_TICK 0.6 |
| `periodLogged` | buzz 0.2 to 0.6 for 180 ms, then 0.9, 0.4 | QUICK_RISE 0.5, THUD 0.7 |
| `saved` | 0.5, then 0.8 after 90 ms | CLICK 0.5, CLICK 0.8 |
| `warning` `wrongPin` | the system's own | REJECT or two clicks |
| `opening` | 0.45, 0.6 at 250 ms, a hum rising to 0.5, then 0.9, 0.3 at 650 ms | TICK, LOW_TICKs, THUD |

## Opening (`Opening`, `app/opening.dart`)
The launch screen is plain plum `#3A1230` in both looks. A drop falls and lands at 250 ms, the moon draws itself round it, and at
650 ms the logo pops. After 850 ms it hands over in 350 ms: the drop becomes the bead of the ring (`OpeningPlace.ring`), or the logo
goes to its place on the lock or in setup (`OpeningPlace.mark`). If the page is not ready the logo waits without moving. It draws nothing about the user. A tap ends it.
- `full`: everyone, also at the first launch and without data. `soft`: in a pregnancy the drop fades in and does not fall.
- `plain`: a fade, for reduced motion and after a loss. After 30 minutes away or unlocking, a short fade.

## Feel lab (`Lab`, `screens/feel_lab.dart`)
You, Haptics, Feel lab, only in debug builds and with `--dart-define=FEEL_LAB=true`. Android test builds need that switch, and a
store build must never have it. One example of each interaction
(`feel_examples.dart`, made-up data only), a slider for each spring and effect, slow motion, the 4 pt grid, and "Copy my settings".
A new interaction gets an example here.

## Accessibility
- Contrast 4.5:1 for text, 3:1 for large text and icons. `parts_test.dart` checks the palette.
- Check every screen at 320 wide and at 200% text. At large text the ring's answer moves below the ring.
- The ring is an adjustable control that says date, state and "estimate". The day also changes by tap and arrow keys.
- Only the bead takes a drag. Anywhere else on the ring the page scrolls.
