/*
 * Generates the Dart content and taxonomy files from the TypeScript source so
 * health text is copied, never retyped, and writes a fixture that proves the
 * two match. Run `dart format mobile/lib/domain` afterwards.
 */
import { writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { it } from 'vitest'
import * as articles from '../../src/content/articles'
import * as relief from '../../src/content/perimenopauseRelief'
import * as guide from '../../src/content/pregnancyGuide'
import { PREGNANCY_WEEKS } from '../../src/content/pregnancyWeeks'
import * as tracker from '../../src/content/trackerCatalog'
import * as ttc from '../../src/content/ttcGuide'
import * as tax from '../../src/db/taxonomy'
import { writeFixture } from './write'

const DOMAIN = resolve(__dirname, '../../../mobile/lib/domain')

const text = (value: string) =>
  `'${value.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$').replace(/\n/g, '\\n')}'`

/** `types` names the Dart class for each object field path; '' is the root. */
function dart(value: unknown, types: Record<string, string>, path = ''): string {
  if (typeof value === 'string') return text(value)
  if (typeof value === 'number' || typeof value === 'boolean') return String(value)
  if (Array.isArray(value)) return `[${value.map((item) => dart(item, types, path)).join(', ')}${value.length ? ',' : ''}]`
  const type = types[path]
  if (!type) throw new Error(`No Dart class for "${path}"`)
  const fields = Object.entries(value as object).map(
    ([key, item]) => `${key}: ${dart(item, types, path ? `${path}.${key}` : key)}`,
  )
  return `${type}(${fields.join(', ')},)`
}
const map = (value: object) =>
  `{${Object.entries(value).map(([key, item]) => `${text(key)}: ${typeof item === 'number' ? item : text(item as string)}`).join(', ')},}`

function classFor(name: string, fields: Record<string, string>): string {
  const names = Object.keys(fields)
  return `class ${name} {
  const ${name}({${names.map((n) => (fields[n].endsWith('?') ? `this.${n}` : `required this.${n}`)).join(', ')},});
  ${names.map((n) => `final ${fields[n]} ${n};`).join('\n  ')}

  Map<String, Object?> toJson() => {${names
    .map((n) => `'${n}': ${fields[n].startsWith('List<') && !fields[n].includes('String') ? `[for (final item in ${n}) item.toJson()]` : n}`)
    .join(', ')},};
}
`
}

function writeDart(file: string, source: string, body: string) {
  writeFileSync(
    resolve(DOMAIN, file),
    `// Port of ${source}. The text was generated from the TypeScript source by\n// app/scripts/fixtures/content.export.ts, so it matches word for word.\n${body}`,
  )
}

const S = 'String'
const L = 'List<String>'

it('exports content and taxonomy', () => {
  const strings = (name: string, value: readonly string[]) => `const List<String> ${name} = ${dart([...value], {})};\n`
  const list = (name: string, type: string, value: readonly unknown[], extra: Record<string, string> = {}) =>
    `const List<${type}> ${name} = ${dart(value, { '': type, ...extra })};\n`

  writeDart(
    'taxonomy.dart',
    'app/src/db/taxonomy.ts',
    `//
// Symptom and mood names are also the values stored in users' encrypted logs,
// so they must not be renamed.
library;

${classFor('TaxonomyOption', { id: S, label: S, icon: 'String?' })}
${classFor('TrackerGroup', { id: S, label: S, description: S, tone: S, items: L })}
const Map<String, String> contraceptionMethodLabels = ${map(tax.CONTRACEPTION_METHOD_LABELS)};

/// Methods with a regular renewal cadence, used to suggest an interval.
const Map<String, int> contraceptionRenewalDays = ${map(tax.CONTRACEPTION_RENEWAL_DAYS)};

${list('flows', 'TaxonomyOption', tax.FLOWS)}
${strings('symptoms', tax.SYMPTOMS)}
${strings('moods', tax.MOODS)}
const Map<String, String> symptomIcons = ${map(tax.SYMPTOM_ICONS)};
const Map<String, String> moodIcons = ${map(tax.MOOD_ICONS)};
String symptomIcon(String name) => symptomIcons[name] ?? '';
String moodIcon(String name) => moodIcons[name] ?? '';

${list('discharges', 'TaxonomyOption', tax.DISCHARGES)}
${list('sexOptions', 'TaxonomyOption', tax.SEX_OPTIONS)}
${list('symptomSeverities', 'TaxonomyOption', tax.SYMPTOM_SEVERITIES)}
${list('symptomImpairments', 'TaxonomyOption', tax.SYMPTOM_IMPAIRMENTS)}
${list('pregnancyTestResults', 'TaxonomyOption', tax.PREGNANCY_TEST_RESULTS)}
${list('digestionEvents', 'TaxonomyOption', tax.DIGESTION_EVENTS)}
${list('activityEvents', 'TaxonomyOption', tax.ACTIVITY_EVENTS)}
${list('lifestyleEvents', 'TaxonomyOption', tax.LIFESTYLE_EVENTS)}
${list('trackerGroups', 'TrackerGroup', tax.TRACKER_GROUPS)}
/// Symptoms surfaced more prominently in perimenopause mode.
${strings('periSymptoms', tax.PERI_SYMPTOMS)}`,
  )

  writeDart(
    'content/articles.dart',
    'app/src/content/articles.ts',
    `library;

${classFor('Article', { slug: S, title: S, category: S, minutes: 'int', body: L })}
${list('articles', 'Article', articles.ARTICLES)}
Article? articleBySlug(String slug) => articles.where((article) => article.slug == slug).firstOrNull;
`,
  )
  writeDart(
    'content/content_source.dart',
    'the `*_SOURCES` shape shared by app/src/content',
    `library;\n\n${classFor('ContentSource', { label: S, url: S })}`,
  )
  writeDart(
    'content/perimenopause_relief.dart',
    'app/src/content/perimenopauseRelief.ts',
    `library;

import 'content_source.dart';

/// Low-risk organization prompts, not personalized treatment recommendations.
${classFor('ReliefOption', { id: S, domain: S, title: S, intro: S, tryNow: L, askAbout: L, sourceUrl: S })}
${list('perimenopauseRelief', 'ReliefOption', relief.PERIMENOPAUSE_RELIEF)}
${list('perimenopauseSources', 'ContentSource', relief.PERIMENOPAUSE_SOURCES)}`,
  )
  writeDart(
    'content/ttc_guide.dart',
    'app/src/content/ttcGuide.ts',
    `library;

import 'content_source.dart';

${classFor('TtcGuideCard', { id: S, title: S, body: S, sourceUrl: S })}
${list('ttcGuide', 'TtcGuideCard', ttc.TTC_GUIDE)}
${list('ttcSources', 'ContentSource', ttc.TTC_SOURCES)}`,
  )
  const weeks = Array.from({ length: 43 }, (_, week) => guide.pregnancyWeekDetail(week))
  writeDart(
    'content/pregnancy_guide.dart',
    'app/src/content/pregnancyGuide.ts and pregnancyWeeks.ts',
    `library;

import 'content_source.dart';

${classFor('PregnancyWeekDetail', { week: 'int', trimester: 'int', title: S, overview: S, development: S, body: S, focus: S })}
${classFor('PregnancyChecklistItem', { id: S, label: S, detail: S })}
${classFor('PregnancyChecklistGroup', { id: S, title: S, weeks: S, items: 'List<PregnancyChecklistItem>' })}
${classFor('PregnancyFaq', { id: S, question: S, answer: S, sourceUrl: S })}
const String _overview = ${text(weeks[0].overview)};
const List<String> _bodyByTrimester = ${dart([weeks[0], weeks[14], weeks[28]].map((w) => w.body), {})};

/// Development copy with the last week each entry covers.
const List<(int, String)> _development = [${weeks
      .filter((w, i) => w.development !== weeks[i + 1]?.development)
      .map((w) => `(${w.week}, ${text(w.development)})`)
      .join(', ')},];
${strings('_focus', weeks.map((w) => w.focus))}
/// Details for a gestational week, clamped to 0–42.
PregnancyWeekDetail pregnancyWeekDetail(int week) {
  final safe = week.clamp(0, 42);
  final trimester = safe < 14 ? 1 : safe < 28 ? 2 : 3;
  return PregnancyWeekDetail(
    week: safe,
    trimester: trimester,
    title: 'Week $safe',
    overview: _overview,
    development: _development.firstWhere((entry) => safe <= entry.$1).$2,
    body: _bodyByTrimester[trimester - 1],
    focus: _focus[safe],
  );
}

/// One line per gestational week (LMP-dated); the index is the week number.
${strings('pregnancyWeeks', PREGNANCY_WEEKS)}
${list('pregnancyChecklists', 'PregnancyChecklistGroup', guide.PREGNANCY_CHECKLISTS, { items: 'PregnancyChecklistItem' })}
${list('pregnancyFaqs', 'PregnancyFaq', guide.PREGNANCY_FAQS)}
${list('pregnancySources', 'ContentSource', guide.PREGNANCY_SOURCES)}`,
  )
  writeDart(
    'content/tracker_catalog.dart',
    'app/src/content/trackerCatalog.ts',
    `library;

import '../daily_log.dart';

${classFor('TrackerSection', { id: S, label: S, description: S, itemCount: 'int' })}
const String trackerCustomizationKey = ${text(tracker.TRACKER_CUSTOMIZATION_KEY)};

${list('trackerCatalog', 'TrackerSection', tracker.TRACKER_CATALOG)}
List<String> get defaultTrackerOrder => [for (final section in trackerCatalog) section.id];

class TrackerCustomization {
  const TrackerCustomization({required this.order, required this.hidden});
  final List<String> order;
  final List<String> hidden;

  Map<String, Object?> toJson() => {'order': order, 'hidden': hidden};
}

/// Keeps known ids in their stored order and appends sections added later.
TrackerCustomization normalizeTrackerCustomization(Object? value) {
  final stored = value is Map ? value : const <Object?, Object?>{};
  final known = defaultTrackerOrder;
  Iterable<String> valid(Object? ids) => (stringList(ids) ?? const <String>[]).where(known.contains);
  return TrackerCustomization(
    order: {...valid(stored['order']), ...known}.toList(),
    hidden: valid(stored['hidden']).toSet().toList(),
  );
}
`,
  )

  const customizations: unknown[] = [
    null, 'bad', 5, [], {}, { order: 'x', hidden: 'y' }, { order: ['notes', 'flow', 'unknown', 'notes'], hidden: ['mood', 'unknown', 'mood'] },
    { order: [1, null, 'sleep'], hidden: [2, 'care'] },
  ]
  writeFixture('content', [
    {
      taxonomy: {
        contraceptionMethodLabels: tax.CONTRACEPTION_METHOD_LABELS, contraceptionRenewalDays: tax.CONTRACEPTION_RENEWAL_DAYS,
        flows: tax.FLOWS, symptoms: tax.SYMPTOMS, moods: tax.MOODS, symptomIcons: tax.SYMPTOM_ICONS, moodIcons: tax.MOOD_ICONS,
        discharges: tax.DISCHARGES, sexOptions: tax.SEX_OPTIONS, symptomSeverities: tax.SYMPTOM_SEVERITIES,
        symptomImpairments: tax.SYMPTOM_IMPAIRMENTS, pregnancyTestResults: tax.PREGNANCY_TEST_RESULTS, digestionEvents: tax.DIGESTION_EVENTS,
        activityEvents: tax.ACTIVITY_EVENTS, lifestyleEvents: tax.LIFESTYLE_EVENTS, trackerGroups: tax.TRACKER_GROUPS, periSymptoms: tax.PERI_SYMPTOMS,
      },
      articles: articles.ARTICLES, perimenopauseRelief: relief.PERIMENOPAUSE_RELIEF, perimenopauseSources: relief.PERIMENOPAUSE_SOURCES,
      ttcGuide: ttc.TTC_GUIDE, ttcSources: ttc.TTC_SOURCES, pregnancyWeeks: PREGNANCY_WEEKS,
      pregnancyWeekDetails: Array.from({ length: 60 }, (_, i) => ({ week: i - 5, out: guide.pregnancyWeekDetail(i - 5) })),
      pregnancyChecklists: guide.PREGNANCY_CHECKLISTS, pregnancyFaqs: guide.PREGNANCY_FAQS, pregnancySources: guide.PREGNANCY_SOURCES,
      trackerCatalog: tracker.TRACKER_CATALOG,
      customizations: customizations.map((value) => ({ value, out: tracker.normalizeTrackerCustomization(value) })),
    },
  ])
})
