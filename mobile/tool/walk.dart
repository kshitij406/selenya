// Opens every page of the installed app, one after the other, and saves what
// each says and looks like. Built as its own debug app and only ever installed
// on an emulator with test data, because it changes the goal on the way:
//   flutter build apk --debug --target tool/walk.dart
// The result is in files/walk inside the app's own folder.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:selenya/app/app.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/articles.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/tokens.dart';
import 'package:selenya/ui/screens/log.dart';
import 'package:selenya/ui/screens/settings_actions.dart';

final _all = GlobalKey();
final _container = ProviderContainer();
late final Directory _folder;

Future<void> _wait([int ms = 700]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

/// Every element on the page in front, and none that is offstage.
void _visit(Element element, void Function(Element) see) {
  see(element);
  element.debugVisitOnstageChildren((child) => _visit(child, see));
}

Element get _front {
  Element front = WidgetsBinding.instance.rootElement!;
  // The page on top is the last route that is current.
  _visit(front, (element) {
    if (element.widget is Overlay) return;
    final route = element.widget is Scaffold ? ModalRoute.of(element) : null;
    if (route?.isCurrent ?? false) front = element;
  });
  return front;
}

/// The page's text and pictures from top to bottom.
Future<void> _save(String name) async {
  await _wait();
  final said = <String>{};
  ScrollPosition? scroll;
  final front = _front;
  _visit(front, (element) {
    if (element case StatefulElement(:final ScrollableState state)
        when state.axisDirection == AxisDirection.down) {
      scroll ??= state.position;
    }
  });
  scroll?.jumpTo(0);
  for (var part = 1; part < 14; part++) {
    await _wait(250);
    _visit(front, (element) {
      final widget = element.widget;
      final text = switch (widget) {
        RichText() => widget.text.toPlainText(),
        Semantics(:final properties) => [
          properties.label,
          properties.value,
        ].nonNulls.map((text) => '($text)').join(' '),
        _ => '',
      };
      if (text.trim().isNotEmpty) said.add(text.replaceAll('\n', ' / '));
    });
    final page =
        _all.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await page.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('${_folder.path}/$name-$part.png')
        .writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
    final at = scroll;
    if (at == null || at.pixels >= at.maxScrollExtent - 1) break;
    at.jumpTo(
      (at.pixels + at.viewportDimension * 0.7).clamp(0, at.maxScrollExtent),
    );
  }
  await File('${_folder.path}/$name.txt').writeAsString(said.join('\n'));
}

Future<void> _walk() async {
  final store = _container.read(storeProvider);
  final router = _container.read(routerProvider);
  // It lies over Summary, Calendar and Cycles until it has been read.
  await store.updateNoticeDone();
  while (router.canPop()) {
    router.pop();
    await _wait();
  }
  Future<void> page(String route, String name) async {
    router.push(route).ignore();
    await _save(name);
    router.pop();
    await _wait(400);
  }

  Future<void> goal(String goal) async {
    await setGoal(
      store,
      await _container.read(profileProvider.future),
      goal,
      hasPregnancyDate: true,
    );
    await _wait();
  }

  for (final (id, route, name) in [
    ('pregnancy', Routes.pregnancy, 'pregnancy'),
    ('ttc', Routes.ttc, 'trying'),
    ('peri', Routes.perimenopause, 'perimenopause'),
    ('cycle', null, ''),
  ]) {
    await goal(id);
    router.go(Routes.today);
    await _save('summary-$id');
    await page(Routes.you, 'you-$id');
    if (route != null) await page(route, name);
    for (final tab in [Routes.calendar, Routes.cycles]) {
      router.go(tab);
      await _save('${tab.substring(1)}-$id');
    }
    router.go(Routes.today);
  }
  for (final route in [
    Routes.privacy,
    Routes.appearance,
    Routes.appIcon,
    for (final part in SettingsPart.values) Routes.settings(part),
    Routes.unreadable,
    Routes.insights,
    Routes.article(articles.first.slug),
    Routes.trackers,
    Routes.contraception,
    Routes.assistant,
    Routes.doctorReport,
    Routes.cycleLength,
    Routes.bleeding,
    Routes.symptoms,
    Routes.symptomsByPhase,
    Routes.temperature,
    Routes.ovulationTests,
    Routes.completeness,
    Routes.repeats,
  ]) {
    await page(route, route.substring(1).replaceAll('/', '-'));
  }
  final context = _front;
  for (final (name, date, safety) in [
    ('log-today', _container.read(todayProvider), false),
    ('log-safety', _container.read(todayProvider), true),
  ]) {
    openLog(context, date, safety: safety).ignore();
    await _save(name);
    router.pop();
    await _wait(400);
  }
  await store.setSetting(SK.partnerViewerMode, 'true');
  await _wait();
  await _save('summary-partner');
  await page(Routes.you, 'you-partner');
  openLog(_front, _container.read(todayProvider)).ignore();
  await _save('log-partner');
  router.pop();
  await store.removeSetting(SK.partnerViewerMode);
  await _looks();
}

/// The three tabs with an ordinary cycle, light and dark. Comes last, because
/// it adds to the data.
Future<void> _looks() async {
  final store = _container.read(storeProvider);
  final router = _container.read(routerProvider);
  final today = _container.read(todayProvider);
  await store.putHealthProfile({
    'conditions': <String>[],
    'reproductive': {'contraception': 'unknown'},
  });
  for (final entry in await store.contraceptionRegimens()) {
    await store.deleteContraceptionRegimen(entry.id);
  }
  for (final start in [97, 69, 41, 12]) {
    for (var day = 0; day < 5; day++) {
      await store.putDailyLog(
        DailyLog({'date': addDays(today, day - start), 'flow': 'medium'}),
      );
    }
  }
  await store.putDailyLog(
    DailyLog({'date': today, 'pregnancyTest': 'negative'}),
  );
  for (final look in ['light', 'dark']) {
    await store.setSetting(SK.appearance, look);
    router.go(Routes.today);
    await _wait(1500);
    await _save('$look-question');
  }
  await store.putHealthProfile({
    'reproductive': {'contraception': 'none'},
  });
  for (final look in ['light', 'dark']) {
    await store.setSetting(SK.appearance, look);
    for (final (tab, name) in [
      (Routes.today, 'summary'),
      (Routes.calendar, 'calendar'),
      (Routes.cycles, 'cycles'),
    ]) {
      router.go(tab);
      await _wait(1500);
      await _save('$look-$name');
    }
  }
  final device = _container.read(deviceProvider);
  final before = await device.uptime();
  await _wait(1000);
  await File('${_folder.path}/uptime.txt')
      .writeAsString('$before, a second later ${await device.uptime()}');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerDesignFontLicences();
  final support = await getApplicationSupportDirectory();
  _folder = Directory('${support.path}/walk');
  if (_folder.existsSync()) _folder.deleteSync(recursive: true);
  _folder.createSync();
  runApp(
    RepaintBoundary(
      key: _all,
      child: UncontrolledProviderScope(
        container: _container,
        child: const SelenyaApp(),
      ),
    ),
  );
  Object? failure;
  try {
    await _container.read(startupProvider.future);
    await _wait(1500);
    await _save('unlock');
    _container.read(sessionProvider.notifier).unlock();
    await _wait(1500);
    await _walk();
  } on Object catch (error, stack) {
    // Test data only, so the text is safe to keep.
    failure = '$error\n$stack';
  }
  await File('${support.path}/walk/done').writeAsString('${failure ?? 'ok'}');
}
