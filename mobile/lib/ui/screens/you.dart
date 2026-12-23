import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device_facts.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/legacy_migration.dart';
import '../../domain/content/articles.dart';
import '../../domain/content/tracker_catalog.dart';
import '../../domain/contraception.dart';
import '../../domain/engine/reminder_preferences.dart';
import '../../domain/health_profile.dart';
import '../../domain/setting_keys.dart';
import '../../domain/taxonomy.dart';
import '../design/loading.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'appearance.dart';
import 'haptics_screen.dart';
import 'backup.dart' show unreadableTitle;
import 'page_actions.dart';
import 'settings_actions.dart';

/// What is tracked, privacy, and one row for each group of settings.
class YouScreen extends ConsumerStatefulWidget {
  const YouScreen({super.key});
  @override
  ConsumerState<YouScreen> createState() => _YouScreenState();
}

class _YouScreenState extends ConsumerState<YouScreen> with PageActions {
  static const _goals = [
    (id: 'cycle', label: 'My cycle', glyph: Glyphs.flow),
    (id: 'ttc', label: 'Trying', glyph: Glyphs.fertile),
    (id: 'pregnancy', label: 'Pregnancy', glyph: Glyphs.bump),
    (id: 'peri', label: 'Perimenopause', glyph: Glyphs.temperature),
  ];

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    final profile = ref.watch(profileProvider).value;
    if (settings == null || profile == null) {
      return const LoadingPage(label: 'Loading your settings');
    }
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final facts = ref.watch(deviceFactsProvider).value;
    final icon = ref.watch(appIconProvider).value;
    final unreadable = leftBehind(settings).length;
    return SubScreen(
      title: 'You',
      close: true,
      children: [
        if (unreadable > 0)
          RowsCard(
            rows: [
              CardRow(
                title: unreadableTitle(unreadable),
                text: 'They are still in the old copy on this phone.',
                glyph: Glyphs.warning,
                onTap: () => _open(Routes.unreadable),
              ),
            ],
          ),
        _goalCard(settings, profile),
        DarkCard(
          title: 'Private to you',
          text: ref.watch(pinSetProvider) ? 'PIN on' : 'PIN off',
          glyph: Glyphs.lock,
          onTap: () => _open(Routes.privacy),
        ),
        RowsCard(
          rows: [
            if (!ref.watch(partnerViewProvider).active)
              CardRow(
                title: 'Your details',
                text: 'Age, usual cycle, conditions',
                glyph: Glyphs.edit,
                onTap: () => _open(Routes.details),
              ),
            CardRow(
              title: 'Reminders',
              text: _reminders(settings, profile),
              glyph: Glyphs.reminder,
              onTap: () => _open(Routes.settings(SettingsPart.reminders)),
            ),
            CardRow(
              title: 'What you log',
              text: _shown(settings),
              glyph: Glyphs.trackers,
              onTap: () => _open(Routes.trackers),
            ),
            CardRow(
              title: 'Medicine',
              text: _medicine(),
              glyph: Glyphs.contraception,
              onTap: () => _open(Routes.contraception),
            ),
          ],
        ),
        RowsCard(
          rows: [
            CardRow(
              title: 'Backup and export',
              text: 'Save your data or bring it back',
              glyph: Glyphs.backup,
              onTap: () => _open(Routes.settings(SettingsPart.backup)),
            ),
            CardRow(
              title: 'Partner sharing',
              text: 'Not available in this version',
              glyph: Glyphs.partner,
              onTap: () => _open(Routes.settings(SettingsPart.partner)),
            ),
            if (ios)
              CardRow(
                title: 'Apple Health',
                text: switch (facts?.health) {
                  null => null,
                  final health when !health.available =>
                    'Not available in this version',
                  final health when health.authorization == 'granted' =>
                    'Connected',
                  _ => 'Not connected',
                },
                glyph: Glyphs.heart,
                onTap: () => _open(Routes.settings(SettingsPart.health)),
              ),
          ],
        ),
        RowsCard(
          rows: [
            CardRow(
              title: 'For your doctor',
              text: 'Make a summary to share',
              glyph: Glyphs.report,
              onTap: () => _open(Routes.doctorReport),
            ),
            CardRow(
              title: 'Learn',
              text: '${articles.length} short articles',
              glyph: Glyphs.article,
              onTap: () => _open(Routes.insights),
            ),
            CardRow(
              title: 'Assistant',
              text: !ref.watch(assistantAllowedProvider)
                  ? 'For adults only'
                  : switch (facts?.aiKeys.contains(_provider(settings))) {
                      null => null,
                      true => 'On',
                      false => 'Off',
                    },
              glyph: Glyphs.assistant,
              onTap: () => _open(Routes.assistant),
            ),
          ],
        ),
        RowsCard(
          rows: [
            CardRow(
              title: 'Appearance',
              text: AppearanceScreen.nameOf(ref.watch(appearanceProvider)),
              glyph: Glyphs.appearance,
              onTap: () => _open(Routes.appearance),
            ),
            CardRow(
              title: 'Haptics',
              text: HapticsScreen.nameOf(ref.watch(hapticLevelProvider)),
              glyph: Glyphs.phone,
              onTap: () => _open(Routes.haptics),
            ),
            if (icon != null)
              CardRow(
                title: 'App icon',
                text: icon.label,
                glyph: Glyphs.phone,
                onTap: () => _open(Routes.appIcon),
              ),
            CardRow(
              title: 'Help and about',
              glyph: Glyphs.help,
              onTap: () => _open(Routes.settings(SettingsPart.about)),
            ),
          ],
        ),
      ],
    );
  }

  /// The rows say what may have changed on the page that was open.
  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) ref.invalidate(deviceFactsProvider);
  }

  Widget _goalCard(Map<String, String> settings, HealthProfile profile) {
    final dated = storedPregnancyDating(profile, settings) != null;
    final guide = switch (profile.primaryGoal) {
      'ttc' => (
        title: 'Your daily guide',
        text: 'Fertile days and tests',
        glyph: Glyphs.conceive,
        route: Routes.ttc,
      ),
      'pregnancy' => (
        title: dated ? 'Your pregnancy' : 'Add your pregnancy date',
        text: dated ? 'Weeks and checklist' : 'Needed to show your week',
        glyph: Glyphs.heart,
        route: Routes.pregnancy,
      ),
      'peri' => (
        title: 'Your perimenopause page',
        text: 'Changes and symptoms over time',
        glyph: Glyphs.graphs,
        route: Routes.perimenopause,
      ),
      _ => null,
    };
    Widget choice(int index) {
      final goal = _goals[index];
      return GlyphChoice(
        goal.label,
        glyph: goal.glyph,
        selected: profile.primaryGoal == goal.id,
        onTap: () => runEdit(
          () => setGoal(
            ref.read(storeProvider),
            profile,
            goal.id,
            hasPregnancyDate: dated,
          ),
          failure: 'This could not be changed.',
        ),
      );
    }

    return DesignCard(
      title: 'What are you tracking?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          // Two beside each other would make the longest word tiny.
          if (TypeScale.isLarge(context) ||
              MediaQuery.sizeOf(context).width < 350)
            for (final index in [0, 1, 2, 3]) choice(index)
          else
            for (final index in [0, 2])
              Row(
                spacing: Space.s8,
                children: [
                  Expanded(child: choice(index)),
                  Expanded(child: choice(index + 1)),
                ],
              ),
          if (guide != null)
            CardRow(
              title: guide.title,
              text: guide.text,
              glyph: guide.glyph,
              onTap: () => _open(guide.route),
            ),
        ],
      ),
    );
  }

  String _reminders(Map<String, String> settings, HealthProfile profile) {
    final preferences = storedReminders(
      settings,
      profile,
      timeZone: 'UTC',
      today: ref.watch(todayProvider),
    );
    final on = [
      for (final (index, plan) in preferences.plans.indexed)
        if (plan.enabled) reminderDefinitions[index].label,
    ];
    if (!ref.watch(notificationsProvider).available) {
      return 'Not available in this version';
    }
    if (on.isNotEmpty &&
        profile.section('permissions')['notifications'] == 'denied') {
      return 'Blocked in your phone settings';
    }
    return switch (on) {
      [] => 'Off',
      [final only] => only,
      _ => '${on.length} on',
    };
  }

  String _shown(Map<String, String> settings) {
    Object? stored;
    try {
      stored = jsonDecode(settings[trackerCustomizationKey] ?? '{}');
    } on FormatException {
      stored = null;
    }
    final TrackerCustomization(:order, :hidden) = normalizeTrackerCustomization(
      stored,
    );
    return hidden.isEmpty
        ? 'Everything is shown'
        : '${order.length - hidden.length} of ${order.length} shown';
  }

  String _medicine() {
    final active = activeContraceptionRegimen(
      ref.watch(regimensProvider).value ?? const [],
      ref.watch(todayProvider),
    );
    if (active == null) return 'Contraception and medicine history';
    final product = active.productName?.trim() ?? '';
    return product.isNotEmpty
        ? product
        : contraceptionMethodName(active.method);
  }

  static String _provider(Map<String, String> settings) =>
      aiKeyNames.containsKey(settings[SK.aiProvider])
      ? settings[SK.aiProvider]!
      : 'anthropic';
}
