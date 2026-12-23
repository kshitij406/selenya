import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/reminders.dart';
import '../../domain/engine/reminder_preferences.dart';
import '../../domain/engine/reminders.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/loading.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'page_actions.dart';
import 'settings_actions.dart';

final timeZoneProvider = FutureProvider<String>(
  (ref) => ref.watch(deviceProvider).timeZone(),
);

const _glyphs = {
  'period': Glyphs.calendar,
  'cycle': Glyphs.flow,
  'contraception': Glyphs.contraception,
  'medication': Glyphs.care,
  'bbt': Glyphs.temperature,
  'opk': Glyphs.test,
  'pregnancy': Glyphs.bump,
  'lifestyle': Glyphs.lifestyle,
};

/// The saved reminders, read once.
Future<ReminderPreferences> storedRemindersNow(WidgetRef ref) async {
  final store = ref.read(storeProvider);
  final zone = ref.read(deviceProvider).timeZone();
  final today = ref.read(todayProvider);
  return storedReminders(
    await store.settings(),
    await store.healthProfile(),
    timeZone: await zone,
    today: today,
  );
}

/// The saved reminders, and saving a change to them.
mixin _Reminders<T extends ConsumerStatefulWidget>
    on ConsumerState<T>, PageActions<T> {
  /// Shown until the store reports the saved version.
  ReminderPreferences? _pending;

  /// Null while loading.
  ReminderPreferences? watchPreferences() {
    final settings = ref.watch(settingsProvider).value;
    final profile = ref.watch(profileProvider).value;
    final zone = ref.watch(timeZoneProvider);
    final today = ref.watch(todayProvider);
    if (settings == null || profile == null || zone.isLoading) return null;
    return _pending ??
        storedReminders(
          settings,
          profile,
          timeZone: zone.value ?? 'UTC',
          today: today,
        );
  }

  Future<void> save(ReminderPreferences next, {bool ask = false}) async {
    if (busy) return;
    if (!ref.read(partnerViewProvider).active) setState(() => _pending = next);
    await run(
      () => saveReminders(
        ref.read(storeProvider),
        ref.read(notificationsProvider),
        next,
        ref.read(clockProvider)(),
        periodDate: ref.read(periodReminderProvider),
        askPermission: ask,
      ),
      failure: 'Could not update local reminders.',
    );
    if (mounted) setState(() => _pending = null);
  }
}

String _clock(BuildContext context, String value) =>
    _timeOfDay(value).format(context);

TimeOfDay _timeOfDay(String value) {
  final [hour, minute] = value.split(':').map(int.parse).toList();
  return TimeOfDay(hour: hour, minute: minute);
}

/// Null when the clock dialog was closed.
Future<String?> _pickTime(
  BuildContext context,
  String value,
  String help,
) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: _timeOfDay(value),
    helpText: help,
  );
  if (picked == null) return null;
  String two(int part) => '$part'.padLeft(2, '0');
  return '${two(picked.hour)}:${two(picked.minute)}';
}

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});
  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen>
    with PageActions, _Reminders {
  @override
  Widget build(BuildContext context) {
    final preferences = watchPreferences();
    if (preferences == null) {
      return const LoadingPage(label: 'Loading reminders');
    }
    final available = ref.watch(notificationsProvider).available;
    final blocked =
        ref
            .watch(profileProvider)
            .value!
            .section('permissions')['notifications'] ==
        'denied';
    final on = preferences.plans.where((plan) => plan.enabled).length;
    final quiet = preferences.quietHours;
    final soft = Palette.of(context).soft;
    return SubScreen(
      title: 'Reminders',
      note: busy
          ? 'Saving…'
          : on == 0
          ? 'All off'
          : '$on on',
      children: [
        if (!available)
          const NoticeCard(
            title: 'Reminders are unavailable',
            text: 'Reminders cannot be delivered in this version yet. Your choices are kept on this device.',
            glyph: Glyphs.warning,
          )
        else if (blocked)
          const NoticeCard(
            title: 'Notifications are blocked',
            text: 'Turn them on for Selenya in your phone settings.',
            glyph: Glyphs.warning,
          ),
        RowsCard(
          rows: [
            for (final definition in reminderDefinitions)
              _plan(preferences, definition),
          ],
        ),
        RowsCard(
          rows: [
            SwitchRow(
              title: 'Private previews',
              text: preferences.privatePreviews
                  ? 'Lock screens show one neutral sentence.'
                  : 'Use broad category wording, never results or predictions.',
              glyph: Glyphs.privacy,
              on: preferences.privatePreviews,
              onChanged: busy
                  ? null
                  : (value) => save(
                      withReminderGlobals(preferences, privatePreviews: value),
                    ),
            ),
            CardRow(
              title: 'Quiet hours',
              text: quiet.enabled
                  ? '${_clock(context, quiet.start)} to ${_clock(context, quiet.end)}'
                  : 'Off',
              glyph: Glyphs.sleep,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const QuietHoursScreen(),
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '${available ? 'No account or server is used to deliver these notifications. ' : ''}'
            'Estimates, tests, and medication logs stay informational. A notification never confirms fertility, pregnancy, contraception protection, or a diagnosis.',
            style: TypeScale.small.copyWith(color: soft),
          ),
        ),
      ],
    );
  }

  Widget _plan(ReminderPreferences preferences, ReminderDefinition definition) {
    final plan = preferences.plan(definition.id);
    final time = _clock(context, plan.localTime);
    final arrival = quietArrival(plan.localTime, plan.quietHours);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchRow(
          title: definition.label,
          text:
              definition.id == 'period' &&
                  plan.enabled &&
                  ref.watch(periodReminderProvider) == null
              ? '${definition.detail} · There is no estimate right now'
              : '${definition.detail} · ${definition.cadence}',
          glyph: _glyphs[definition.id] ?? Glyphs.reminder,
          on: plan.enabled,
          onChanged: busy
              ? null
              : (value) => save(
                  updateReminderPlan(
                    preferences,
                    definition.id,
                    enabled: value,
                  ),
                  ask: value,
                ),
        ),
        if (plan.enabled)
          Padding(
            padding: const EdgeInsets.only(left: 54, bottom: 10),
            child: MergeSemantics(
              child: Semantics(
                label: '${definition.label} reminder time',
                child: PillButton(
                  time,
                  small: true,
                  look: ButtonLook.plain,
                  onTap: busy
                      ? null
                      : () async {
                          final picked = await _pickTime(
                            context,
                            plan.localTime,
                            '${definition.label} reminder time',
                          );
                          if (picked == null || !mounted) return;
                          await save(
                            updateReminderPlan(
                              preferences,
                              definition.id,
                              localTime: picked,
                            ),
                          );
                        },
                ),
              ),
            ),
          ),
        if (plan.enabled && arrival != null)
          Padding(
            padding: const EdgeInsets.only(left: 54, bottom: 12),
            child: Text(
              'Quiet hours move this to ${_clock(context, arrival)}. Change '
              'them below to get it at $time.',
              style: TypeScale.small.copyWith(color: Palette.of(context).soft),
            ),
          ),
      ],
    );
  }
}

class QuietHoursScreen extends ConsumerStatefulWidget {
  const QuietHoursScreen({super.key});
  @override
  ConsumerState<QuietHoursScreen> createState() => _QuietHoursScreenState();
}

class _QuietHoursScreenState extends ConsumerState<QuietHoursScreen>
    with PageActions, _Reminders {
  @override
  Widget build(BuildContext context) {
    final preferences = watchPreferences();
    if (preferences == null) {
      return const LoadingPage(label: 'Loading quiet hours');
    }
    final quiet = preferences.quietHours;

    Future<void> change({bool? enabled, String? start, String? end}) => save(
      withReminderGlobals(
        preferences,
        quietHours: QuietHours(
          enabled: enabled ?? quiet.enabled,
          start: start ?? quiet.start,
          end: end ?? quiet.end,
        ),
      ),
    );

    Widget time(
      String title,
      String value,
      Future<void> Function(String) set,
    ) => CardRow(
      title: title,
      text: _clock(context, value),
      glyph: Glyphs.sleep,
      onTap: busy
          ? null
          : () async {
              final picked = await _pickTime(
                context,
                value,
                'Quiet hours ${title.toLowerCase()}',
              );
              if (picked != null && mounted) await set(picked);
            },
    );

    return SubScreen(
      title: 'Quiet hours',
      children: [
        RowsCard(
          rows: [
            SwitchRow(
              title: 'Quiet hours',
              text: 'Anything inside this window moves to the end time.',
              glyph: Glyphs.sleep,
              on: quiet.enabled,
              onChanged: busy ? null : (value) => change(enabled: value),
            ),
            if (quiet.enabled) ...[
              time('From', quiet.start, (value) => change(start: value)),
              time('Until', quiet.end, (value) => change(end: value)),
            ],
          ],
        ),
      ],
    );
  }
}
