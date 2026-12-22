// Port of app/src/content/ttcGuide.ts. The text was generated from the TypeScript source by
// app/scripts/fixtures/content.export.ts, so it matches word for word.
library;

import 'content_source.dart';

class TtcGuideCard {
  const TtcGuideCard({
    required this.id,
    required this.title,
    required this.body,
    required this.sourceUrl,
  });
  final String id;
  final String title;
  final String body;
  final String sourceUrl;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'sourceUrl': sourceUrl,
  };
}

const List<TtcGuideCard> ttcGuide = [
  TtcGuideCard(
    id: 'window',
    title: 'The window is wider than one day',
    body: 'A calendar fertile window commonly spans the five days before estimated ovulation through one day after. Ovulation can move, so no app can identify a guaranteed conception day.',
    sourceUrl: 'https://www.acog.org/womens-health/faqs/fertility-awareness-based-methods-of-family-planning',
  ),
  TtcGuideCard(
    id: 'bbt',
    title: 'BBT looks backward',
    body: 'A sustained temperature rise can support that ovulation already occurred. Illness, sleep, timing, alcohol, travel, and missing readings can make a chart harder to interpret.',
    sourceUrl: 'https://www.acog.org/womens-health/faqs/evaluating-infertility',
  ),
  TtcGuideCard(
    id: 'opk',
    title: 'An OPK sees an LH rise',
    body: 'A positive urine ovulation test suggests ovulation may follow soon, but it does not prove that an egg was released. Keep the actual test instructions with your log.',
    sourceUrl: 'https://www.acog.org/womens-health/faqs/evaluating-infertility',
  ),
  TtcGuideCard(
    id: 'test',
    title: 'A negative test can change',
    body: 'Testing too early can miss a pregnancy. Follow the timing and reading instructions for the specific test, and repeat after several days if pregnancy still seems possible.',
    sourceUrl: 'https://www.fda.gov/medical-devices/home-use-tests/pregnancy',
  ),
  TtcGuideCard(
    id: 'folic-acid',
    title: 'Plan folic acid before pregnancy',
    body: 'CDC recommends 400 micrograms of folic acid each day for people capable of becoming pregnant. Ask a clinician whether your health history calls for a different plan.',
    sourceUrl: 'https://www.cdc.gov/folic-acid/about/intake-and-sources.html',
  ),
  TtcGuideCard(
    id: 'evaluation',
    title: 'When to ask about an evaluation',
    body: 'ACOG recommends considering an infertility evaluation after 12 months of regular sex without birth control, after 6 months when older than 35, and sooner in some circumstances. A clinician can personalize that timeline.',
    sourceUrl: 'https://www.acog.org/womens-health/faqs/evaluating-infertility',
  ),
];

const List<ContentSource> ttcSources = [
  ContentSource(
    label: 'ACOG: Fertility awareness',
    url: 'https://www.acog.org/womens-health/faqs/fertility-awareness-based-methods-of-family-planning',
  ),
  ContentSource(
    label: 'ACOG: Evaluating infertility',
    url: 'https://www.acog.org/womens-health/faqs/evaluating-infertility',
  ),
  ContentSource(
    label: 'FDA: Home pregnancy tests',
    url: 'https://www.fda.gov/medical-devices/home-use-tests/pregnancy',
  ),
  ContentSource(
    label: 'CDC: Folic acid',
    url: 'https://www.cdc.gov/folic-acid/about/intake-and-sources.html',
  ),
];
