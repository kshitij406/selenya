// Saying that a pregnancy has ended, and the page that stays afterwards. No
// pictures, motion or cheerful words here, whatever the answer was.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/dates.dart';
import '../../domain/pregnancy_end.dart';
import '../components/dialogs.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import '../design/summary_modes.dart' show safetyRow;
import '../design/tokens.dart';
import 'log.dart' show openLog;
import 'page_actions.dart';
import 'reminders.dart' show storedRemindersNow;
import 'settings_actions.dart';
import 'today_model.dart' show pregnancyDatingLabels;

/// Off in every build until a clinician has reviewed it. Tests turn it on.
final pregnancyEndOnProvider = Provider<bool>((_) => pregnancyEndReviewed);

typedef SupportLink = ({String name, String text, String url});

const _psi = (
  name: 'Postpartum Support International',
  text: 'Support after any pregnancy, by phone or text',
  url: 'https://postpartum.net/get-help/psi-helpline/',
);
const _miscarriageUk = (
  name: 'Miscarriage UK',
  text: 'After a miscarriage, ectopic or molar pregnancy',
  url: 'https://www.miscarriageuk.org/',
);
const _tommys = (
  name: 'Tommy’s',
  text: 'Support after the loss of a baby at any stage',
  url: 'https://www.tommys.org/baby-loss-support',
);

/// The organisations to show. Unless someone named a loss, each says for whom
/// it is, and none is chosen for them.
List<SupportLink> supportFor(PregnancyEnd kind) => switch (kind) {
  PregnancyEnd.born => const [
    _psi,
    (
      name: 'NHS: postnatal depression',
      text: 'Signs, and where to get help',
      url: 'https://www.nhs.uk/mental-health/conditions/postnatal-depression/',
    ),
  ],
  PregnancyEnd.loss => const [_miscarriageUk, _tommys, _psi],
  PregnancyEnd.ended || PregnancyEnd.notSaid => const [
    _psi,
    (
      name: 'NHS: recovery after an abortion',
      text: 'What to expect, and when to get help',
      url: 'https://www.nhs.uk/tests-and-treatments/abortion/recovery/',
    ),
    _miscarriageUk,
  ],
};

/// The quiet way in, on the pregnancy page and its settings.
Widget? pregnancyEndRow(BuildContext context, WidgetRef ref) =>
    !ref.watch(pregnancyEndOnProvider) || ref.watch(partnerViewProvider).active
    ? null
    : RowsCard(
        rows: [
          CardRow(
            title: 'If the pregnancy has ended',
            text: 'Stop weekly updates and dates',
            glyph: Glyphs.info,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PregnancyEndScreen(),
              ),
            ),
          ),
        ],
      );

class PregnancyEndScreen extends ConsumerStatefulWidget {
  const PregnancyEndScreen({super.key});
  @override
  ConsumerState<PregnancyEndScreen> createState() => _PregnancyEndScreenState();
}

class _PregnancyEndScreenState extends ConsumerState<PregnancyEndScreen>
    with PageActions {
  PregnancyEnd? _kind;
  bool _showsHistory = true;

  Future<void> _save(PregnancyEnd kind) => runEdit(() async {
    await endPregnancy(
      ref.read(storeProvider),
      ref.read(notificationsProvider),
      await storedRemindersNow(ref),
      kind,
      showsHistory: _showsHistory,
      today: ref.read(todayProvider),
      now: ref.read(clockProvider)(),
    );
    if (!mounted) return null;
    // The pages below still belong to the pregnancy, and this one and Dates are
    // not the router's own.
    final router = GoRouter.of(context);
    Navigator.of(context).popUntil((route) => route.settings is Page);
    router.go(Routes.today);
    return null;
  }, failure: 'This could not be saved. Please try again.');

  @override
  Widget build(BuildContext context) => PlainLook(
    child: SubScreen(
      title: 'If the pregnancy has ended',
      plain: true,
      wraps: true,
      children: [
        RowsCard(
          rows: [
            for (final kind in PregnancyEnd.values)
              CheckRow(
                title: kind.label,
                selected: _kind == kind,
                onTap: () => setState(() => _kind = kind),
              ),
          ],
        ),
        const DesignCard(
          child: Text(
            'When you save, weekly updates, due dates and predictions stop. '
            'Reminders are turned off, except medication and contraception. '
            'Everything you logged stays saved.',
          ),
        ),
        RowsCard(
          rows: [
            SwitchRow(
              title: 'Show the pregnancy dates',
              text: 'On the page “After your pregnancy”. You can change this later',
              glyph: Glyphs.calendar,
              on: _showsHistory,
              onChanged: (on) => setState(() => _showsHistory = on),
            ),
          ],
        ),
        PillButton(
          'Save',
          look: ButtonLook.dark,
          onTap: _kind == null || busy ? null : () => _save(_kind!),
        ),
      ],
    ),
  );
}

/// Takes the place of the pregnancy page once a pregnancy has ended.
class AfterPregnancyScreen extends ConsumerStatefulWidget {
  const AfterPregnancyScreen(this.ended, {super.key});
  final EndedPregnancy ended;
  @override
  ConsumerState<AfterPregnancyScreen> createState() =>
      _AfterPregnancyScreenState();
}

class _AfterPregnancyScreenState extends ConsumerState<AfterPregnancyScreen>
    with PageActions {
  EndedPregnancy get _ended => widget.ended;

  Future<void> _change({bool? paused, bool? showsHistory}) => runEdit(() async {
    await changeEndedPregnancy(
      ref.read(storeProvider),
      _ended,
      paused: paused,
      showsHistory: showsHistory,
    );
    return null;
  }, failure: 'This could not be changed.');

  Future<void> _undo() async {
    final sure = await confirmDialog(
      context,
      title: 'Go back to the pregnancy?',
      message:
          'Use this if it was saved by mistake. Weekly updates and the due '
          'date come back. Reminders stay off.',
      confirm: 'Go back',
    );
    if (!sure) return;
    await runEdit(() async {
      await undoPregnancyEnd(ref.read(storeProvider), _ended);
      return null;
    }, failure: 'This could not be changed.');
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final readOnly = ref.watch(partnerViewProvider).active;
    final dating = _ended.dating;
    String day(Object? date) => date is String
        ? formatShort(date, Localizations.localeOf(context).toString())
        : 'Not set';
    return PlainLook(
      child: SubScreen(
        title: 'After your pregnancy',
        plain: true,
        wraps: true,
        children: [
          if (!readOnly) safetyRow(() => openLog(context, today, safety: true)),
          RowsCard(
            title: 'Support',
            rows: [
              for (final item in supportFor(_ended.kind))
                CardRow(
                  title: item.name,
                  text: item.text,
                  glyph: Glyphs.help,
                  onTap: () =>
                      ref.read(deviceProvider).openLink(Uri.parse(item.url)),
                ),
            ],
            footer: Text(
              'These open in your browser. Selenya sends them nothing.',
              style: TypeScale.small.copyWith(color: Palette.of(context).soft),
            ),
          ),
          RowsCard(
            rows: [
              SwitchRow(
                title: 'Cycle predictions',
                text: _ended.paused
                    ? 'Off until you turn them on'
                    : 'Estimates start after three periods are logged',
                glyph: Glyphs.calendar,
                on: !_ended.paused,
                onChanged: readOnly ? null : (on) => _change(paused: !on),
              ),
              SwitchRow(
                title: 'Show the pregnancy dates',
                glyph: Glyphs.article,
                on: _ended.showsHistory,
                onChanged: readOnly ? null : (on) => _change(showsHistory: on),
              ),
            ],
          ),
          if (_ended.showsHistory)
            RowsCard(
              title: 'Pregnancy dates',
              rows: [
                if (dating != null) ...[
                  TextRow(
                    title: 'Dates came from',
                    text:
                        '${pregnancyDatingLabels[dating['method']] ?? 'Your entry'}'
                        ', ${day(dating['inputDate'])}',
                  ),
                  TextRow(
                    title: 'Due date in the app',
                    text: day(dating['estimatedDueDate']),
                  ),
                ] else if (_ended.lmp != null)
                  TextRow(
                    title: 'Last period before it',
                    text: day(_ended.lmp),
                  ),
                TextRow(title: 'Saved as ended', text: day(_ended.date)),
              ],
            ),
          if (!readOnly)
            PillButton(
              'This was saved by mistake',
              look: ButtonLook.plain,
              onTap: busy ? null : _undo,
            ),
        ],
      ),
    );
  }
}
