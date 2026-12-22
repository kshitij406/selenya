import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/engine/reminder_preferences.dart';
import '../../domain/engine/reminders.dart';
import '../components/basics.dart';
import '../theme.dart';
import 'settings_actions.dart';

final timeZoneProvider = FutureProvider<String>(
  (ref) => ref.watch(deviceProvider).timeZone(),
);

/// The reminder card in Settings.
class ReminderSettings extends ConsumerStatefulWidget {
  const ReminderSettings({super.key, required this.onMessage});
  final ValueChanged<String?> onMessage;
  @override
  ConsumerState<ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends ConsumerState<ReminderSettings> {
  /// Shown until the store reports the saved version.
  ReminderPreferences? _pending;
  bool _busy = false;

  Future<void> _save(ReminderPreferences next, {bool ask = false}) async {
    if (_busy) return;
    setState(() {
      _pending = next;
      _busy = true;
    });
    String message;
    try {
      message = await saveReminders(
        ref.read(storeProvider),
        ref.read(notificationsProvider),
        next,
        ref.read(clockProvider)(),
        askPermission: ask,
      );
    } on Object {
      message = 'Could not update local reminders.';
    }
    if (!mounted) return;
    setState(() {
      _pending = null;
      _busy = false;
    });
    widget.onMessage(message);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    final profile = ref.watch(profileProvider).value;
    final zone = ref.watch(timeZoneProvider);
    if (settings == null || profile == null || zone.isLoading) {
      return const SizedBox(height: 200);
    }
    final preferences =
        _pending ??
        storedReminders(
          settings,
          profile,
          timeZone: zone.value ?? 'UTC',
          today: ref.watch(todayProvider),
        );
    final active = preferences.plans.where((plan) => plan.enabled).length;
    final available = ref.watch(notificationsProvider).available;
    final blocked = profile.section('permissions')['notifications'] == 'denied';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Semantics(header: true, child: const SectionLabel('Local reminders')),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heading(
                active: active,
                available: available,
                pill: _busy
                    ? 'Saving…'
                    : !available
                    ? 'Unavailable'
                    : blocked
                    ? 'Blocked'
                    : active > 0
                    ? 'Ready'
                    : 'Off',
                blocked: blocked && available,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                child: Column(
                  children: [
                    _SwitchRow(
                      title: 'Private previews',
                      text: preferences.privatePreviews
                          ? 'Lock screens show one neutral sentence.'
                          : 'Use broad category wording, never results or predictions.',
                      value: preferences.privatePreviews,
                      onChanged: _busy
                          ? null
                          : (value) => _save(
                              withReminderGlobals(
                                preferences,
                                privatePreviews: value,
                              ),
                            ),
                    ),
                    const Divider(height: 1, color: AppColors.lineSoft),
                    _SwitchRow(
                      title: 'Quiet hours',
                      text:
                          'Anything inside this window moves to the end time.',
                      value: preferences.quietHours.enabled,
                      onChanged: _busy
                          ? null
                          : (value) => _saveQuiet(preferences, enabled: value),
                    ),
                    if (preferences.quietHours.enabled)
                      _quietTimes(preferences),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.lineSoft),
              for (final (index, definition) in reminderDefinitions.indexed)
                _plan(preferences, definition, index),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 15, 18, 17),
                color: const Color(0xA8F7F0E8),
                child: Text(
                  'Estimates, tests, and medication logs stay informational. A notification never confirms fertility, pregnancy, contraception protection, or a diagnosis.',
                  style: AppText.sans(
                    10,
                    color: AppColors.ink500,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _saveQuiet(
    ReminderPreferences preferences, {
    bool? enabled,
    String? start,
    String? end,
  }) => _save(
    withReminderGlobals(
      preferences,
      quietHours: QuietHours(
        enabled: enabled ?? preferences.quietHours.enabled,
        start: start ?? preferences.quietHours.start,
        end: end ?? preferences.quietHours.end,
      ),
    ),
  );

  Widget _heading({
    required int active,
    required bool available,
    required String pill,
    required bool blocked,
  }) => Container(
    constraints: const BoxConstraints(minHeight: 136),
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF9F3), Color(0xFFF8E9E3)],
      ),
      border: Border(bottom: BorderSide(color: AppColors.lineSoft)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 7,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 12,
          children: [
            Flexible(
              child: Text(
                'QUIETLY ON YOUR DEVICE',
                semanticsLabel: 'Quietly on your device',
                style: AppText.sans(
                  9,
                  weight: 800,
                  color: AppColors.rose700,
                  tracking: 0.16,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: blocked ? AppColors.rose100 : const Color(0xDBE5F2EE),
                border: Border.all(
                  color: blocked ? AppColors.rose200 : const Color(0x292F8584),
                ),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                pill.toUpperCase(),
                semanticsLabel: pill,
                style: AppText.sans(
                  9,
                  weight: 800,
                  color: blocked ? AppColors.red500 : AppColors.teal700,
                  tracking: 0.06,
                ),
              ),
            ),
          ],
        ),
        Text(
          active > 0 ? '$active active' : 'Your time, your rhythm',
          style: AppText.display(26),
        ),
        Text(
          available
              ? 'No account or server is used to deliver these notifications.'
              : 'Reminders cannot be delivered in this version yet. Your choices are kept on this device.',
          style: AppText.sans(12, color: AppColors.ink650, height: 1.45),
        ),
      ],
    ),
  );

  Widget _quietTimes(ReminderPreferences preferences) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.paper100,
      border: Border.all(color: AppColors.lineSoft),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      spacing: 9,
      children: [
        for (final (label, value, onPick) in [
          (
            'From',
            preferences.quietHours.start,
            (String time) => _saveQuiet(preferences, start: time),
          ),
          (
            'Until',
            preferences.quietHours.end,
            (String time) => _saveQuiet(preferences, end: time),
          ),
        ])
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                ExcludeSemantics(
                  child: Text(
                    label.toUpperCase(),
                    style: AppText.sans(
                      9,
                      weight: 800,
                      color: AppColors.ink500,
                      tracking: 0.1,
                    ),
                  ),
                ),
                _TimeButton(
                  label: 'Quiet hours ${label.toLowerCase()}',
                  value: value,
                  onPick: _busy ? null : onPick,
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _plan(
    ReminderPreferences preferences,
    ReminderDefinition definition,
    int index,
  ) {
    final plan = preferences.plan(definition.id);
    final (ink, fill) = switch (index % 3) {
      0 => (AppColors.rose700, AppColors.rose100),
      1 => (AppColors.teal700, AppColors.teal100),
      _ => (const Color(0xFF8D6220), AppColors.yellow100),
    };
    return Container(
      constraints: const BoxConstraints(minHeight: 70),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        gradient: plan.enabled
            ? const LinearGradient(
                colors: [Color(0x7AFBE8E7), Color(0x00FBE8E7)],
                stops: [0, 0.5],
              )
            : null,
        border: const Border(bottom: BorderSide(color: AppColors.lineSoft)),
      ),
      child: Row(
        spacing: 8,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 35,
              height: 35,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(14),
                  topRight: Radius.circular(14),
                  bottomRight: Radius.circular(14),
                  bottomLeft: Radius.circular(6),
                ),
              ),
              child: Text(
                definition.monogram,
                textScaler: TextScaler.noScaling,
                style: AppText.display(16, weight: 700, color: ink),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(definition.label, style: AppText.sans(12, weight: 760)),
                Text(
                  '${definition.detail} · ${definition.cadence}',
                  style: AppText.sans(10, color: AppColors.ink500),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 86,
            child: _TimeButton(
              label: '${definition.label} reminder time',
              value: plan.localTime,
              onPick: _busy || !plan.enabled
                  ? null
                  : (time) => _save(
                      updateReminderPlan(
                        preferences,
                        definition.id,
                        localTime: time,
                      ),
                    ),
            ),
          ),
          Semantics(
            label: '${definition.label} reminder',
            child: AppSwitch(
              value: plan.enabled,
              onChanged: _busy
                  ? null
                  : (value) => _save(
                      updateReminderPlan(
                        preferences,
                        definition.id,
                        enabled: value,
                      ),
                      ask: value,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    child: FittedBox(
      child: Switch(
        value: value,
        onChanged: onChanged,
        activeTrackColor: AppColors.rose500,
        activeThumbColor: AppColors.paper50,
        inactiveTrackColor: AppColors.paper300,
        inactiveThumbColor: AppColors.paper50,
        trackOutlineColor: const WidgetStatePropertyAll(Color(0x14523941)),
      ),
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.text,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String text;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        spacing: 18,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(title, style: AppText.sans(13, weight: 750)),
                Text(
                  text,
                  style: AppText.sans(
                    11,
                    color: AppColors.ink500,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          AppSwitch(value: value, onChanged: onChanged),
        ],
      ),
    ),
  );
}

/// A time such as "21:00" that opens the clock dialog.
class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.label,
    required this.value,
    required this.onPick,
  });
  final String label;
  final String value;
  final ValueChanged<String>? onPick;

  @override
  Widget build(BuildContext context) {
    final [hour, minute] = value.split(':').map(int.parse).toList();
    final time = TimeOfDay(hour: hour, minute: minute);
    final text = time.format(context);
    return Pressable(
      label: '$label, $text',
      excludeChildSemantics: true,
      onTap: onPick == null
          ? null
          : () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: time,
                helpText: label,
              );
              if (picked == null) return;
              String two(int part) => '$part'.padLeft(2, '0');
              onPick!('${two(picked.hour)}:${two(picked.minute)}');
            },
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.all(5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onPick == null ? AppColors.paper100 : AppColors.paper50,
          border: Border.all(
            color: onPick == null
                ? const Color(0x00000000)
                : AppColors.lineMedium,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppText.sans(
            11,
            weight: 700,
            color: onPick == null ? AppColors.ink300 : AppColors.ink800,
          ),
        ),
      ),
    );
  }
}
