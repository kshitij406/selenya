# Health sources and prediction reasoning

Selenya's health outputs are deterministic and non-diagnostic. This file records
what they rest on. It is not a clinical review: no clinician has signed off on
the rules or content (see `TODO.md`).

## Prediction reasoning

Code, in `mobile/lib/domain/engine/`: `cycle.dart` (ported core),
`cycle_forecast.dart` (display forecast), `prediction_context.dart`
(suppress/widen policy).

- **No universal 28-day cycle.** Cycle length varies within and between people
  ([Bull et al., npj Digital Medicine](https://www.nature.com/articles/s41746-019-0152-7)),
  and calendar-app accuracy is limited
  ([prediction study](https://pmc.ncbi.nlm.nih.gov/articles/PMC8504278/)). The
  forecast uses a median of recent completed cycles, not an all-history mean.
- **Ranges, not points.** The range comes from median absolute deviation with a
  minimum floor. Implausible intervals are excluded and disclosed.
- **Baseline recalibration** (`recalibrateBaseline`): the stored baseline cycle
  length changes only after 3 consecutive cycles deviate by more than 2 days.
  One odd cycle never moves it.
- **Fertile window** is educational timing, not a probability and not a safe-day
  claim. It follows the six-day interval ending on ovulation
  ([ASRM](https://www.asrm.org/practice-guidance/practice-committee-documents/optimizing-natural-fertility-a-committee-opinion-2021/)).
- **Evidence labels.** A positive OPK is "suggestive". A sustained BBT shift is
  retrospective support. Neither confirms an ovulation day.
- **Policy layer.** Pregnancy suppresses cycle forecasts. Hormonal
  contraception suppresses ovulation and fertile-window forecasts, because they
  would mislead
  ([CDC](https://www.cdc.gov/contraception/hcp/usspr/combined-hormonal-contraceptives.html)).
  Irregular cycles, PCOS context and perimenopause widen the range and say why.
- **Pregnancy dating** keeps the source and its authority. A clinician-assigned
  due date wins; other calculations stay provisional
  ([ACOG](https://www.acog.org/clinical/clinical-guidance/committee-opinion/articles/2017/05/methods-for-estimating-the-due-date)).
- **Home tests** (pregnancy, OPK) are stored as observations, never read as a
  diagnosis ([FDA](https://www.fda.gov/medical-devices/home-use-tests/pregnancy)).
- **Missing is not zero.** A day only counts as symptom-free if the user marked
  the check-in complete.

## Safety routing

`mobile/lib/domain/engine/safety.dart` returns routine, same-day or emergency guidance for a
few explicit combinations. A no-match is never reassurance.

| Source id | Covers | Source |
|---|---|---|
| `ACOG_ABNORMAL_UTERINE_BLEEDING` | very heavy or persistent bleeding | [ACOG](https://www.acog.org/womens-health/faqs/abnormal-uterine-bleeding) |
| `ACOG_BLEEDING_DURING_PREGNANCY` | bleeding with possible pregnancy | ACOG patient guidance |
| `ACOG_ECTOPIC_PREGNANCY` | sudden severe pelvic pain with possible pregnancy | ACOG patient guidance |
| `ACOG_POSTMENOPAUSAL_BLEEDING` | bleeding after menopause | ACOG patient guidance |
| `NIMH_SELF_HARM_CRISIS` | self-harm thoughts | [NIMH](https://www.nimh.nih.gov/health/topics/suicide-prevention) |
| `NHS_CHEST_PAIN` | chest pain alone | [NHS](https://www.nhs.uk/symptoms/chest-pain/) |
| `NHS_SHORTNESS_OF_BREATH` | trouble breathing alone | [NHS](https://www.nhs.uk/symptoms/shortness-of-breath/) |
| `NHS_FAINTING` | fainting | [NHS](https://www.nhs.uk/symptoms/fainting/) |
| `MEDLINEPLUS_FAINTING` | fainting, and that it is an emergency in pregnancy | [MedlinePlus](https://medlineplus.gov/ency/article/003092.htm) |
| `CDC_MATERNAL_WARNING_SIGNS` | fainting in pregnancy | [CDC](https://www.cdc.gov/hearher/maternal-warning-signs/index.html) |
| `MEDLINEPLUS_LH_TEST` | what a positive ovulation test suggests, and that it is no proof | [MedlinePlus](https://medlineplus.gov/ency/article/007062.htm) |
| `NHS_ECTOPIC_PREGNANCY` | shoulder pain in a possible pregnancy | [NHS](https://www.nhs.uk/conditions/ectopic-pregnancy/symptoms/) |

Contraception (`mobile/lib/domain/contraception.dart`):

| Covers | Source |
|---|---|
| cycle after an emergency pill, and when to test | [CDC](https://www.cdc.gov/contraception/hcp/usspr/emergency-contraception.html) |
| emergency coil stays as the usual method | [NHS](https://www.nhs.uk/contraception/emergency-contraception/) |
| copper coil has no hormones | [NHS](https://www.nhs.uk/contraception/methods-of-contraception/iud-coil/what-is-it/) |
| testing 21 days after unprotected sex | [NHS](https://www.nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test/) |
| periods go on after sterilization | [NHS](https://www.nhs.uk/contraception/methods-of-contraception/female-sterilisation/what-is-it/) |
| up to a year until fertility returns after the injection | [NHS](https://www.nhs.uk/contraception/methods-of-contraception/contraceptive-injection/what-is-it/) |
| periods return some time after the injection | [MedlinePlus](https://medlineplus.gov/druginfo/meds/a604039.html) |
| up to a year until periods are normal after the injection | [NHS 111 Wales](https://111.wales.nhs.uk/Encyclopaedia/c/article/contraceptiveinjection) |
| pregnancy is possible once the injection wears off | [NHS](https://www.nhs.uk/medicines/contraceptive-injections-medroxyprogesterone/common-questions-about-medroxyprogesterone-contraceptive-injections/) |
| test after an emergency pill or coil without a normal period in three weeks | [FPA guide, 2014, reprinted 2016](https://www.alwoodleymedicalcentre.co.uk/images/emergency-contraception-your-guide.pdf) (copy on the site of a GP practice) |

The assistant's own check (`assistant_safety.dart`) uses the same sources. Its crisis lines come from
[NIMH](https://www.nimh.nih.gov/health/topics/suicide-prevention) and the
[NHS](https://www.nhs.uk/mental-health/feelings-symptoms-behaviours/behaviours/help-for-suicidal-thoughts/).

Its replies about overdose, violence and warning signs in pregnancy, on branch `assistant-safety`:

| Covers | Source |
|---|---|
| overdose or poisoning: go in, do not drive, do not make them sick, bring the packaging | [NHS](https://www.nhs.uk/conditions/poisoning/) |
| US poison line, at any time | [MedlinePlus](https://medlineplus.gov/ency/article/002724.htm) |
| US suicide line, call or text | [988 Lifeline](https://988lifeline.org/) |
| UK domestic abuse line, and that an emergency is not needed to call | [NHS](https://www.nhs.uk/live-well/getting-help-for-domestic-violence/), [Refuge](https://www.nationaldahelpline.org.uk/) |
| US domestic violence line | [the Hotline](https://www.thehotline.org/get-help/) |
| others may see calls and visited websites on a phone | [womenshealth.gov](https://womenshealth.gov/relationships-and-safety/domestic-violence/leaving-abusive-relationship) |
| medical advice after pressure on the neck, also without marks | [Gloucestershire Hospitals NHS Trust](https://www.gloshospitals.nhs.uk/about-us/news-media/press-releases-statements/non-fatal-strangulation-there-is-no-safe-way-to-strangle/) |
| warning signs in pregnancy and the year after | [CDC](https://www.cdc.gov/hearher/maternal-warning-signs/index.html) |
| fewer movements: call at once, also at night | [NHS](https://www.nhs.uk/pregnancy/keeping-well/your-babys-movements/) |
| waters or contractions before 37 weeks | [NHS](https://www.nhs.uk/pregnancy/labour-and-birth/premature-labour-and-birth/) |
| fever with a tampon | [NHS](https://www.nhs.uk/conditions/toxic-shock-syndrome/) |
| drooping face, slurred speech | [NHS](https://www.nhs.uk/conditions/stroke/symptoms/) |
| one swollen painful leg | [NHS](https://www.nhs.uk/conditions/deep-vein-thrombosis-dvt/) |

The linked NHS, CDC, NIMH and MedlinePlus pages were read on 23 December 2026. New wording waits for a clinician in
`CLINICAL_REVIEW.md`.

## Platform references

- [Apple HealthKit](https://developer.apple.com/documentation/healthkit): the
  iOS import path.
- Android has no health-data import (Health Connect was removed, see
  `ARCHITECTURE.md`).

## Code provenance

The prediction core is ported from
[Mensinator](https://github.com/EmmaTellblom/Mensinator) (MIT). Kotlin
truncation quirks are kept on purpose so fixtures stay comparable. The
tracker taxonomy (`mobile/lib/domain/taxonomy.dart`) was rebuilt from observing public
tracker apps; icons are emoji placeholders. Selenya does not reuse any other
app's branding, copy, illustrations or models.
