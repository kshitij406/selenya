import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/ui/design/log_screen.dart';
import 'package:selenya/ui/design/sample_screens.dart';

import '../ui/design/support.dart';

SafetyTriageResult _ticked(String answer, {String pregnancy = 'none'}) =>
    evaluateSafetyTriage(
      buildSafetyTriageInput(
        SafetyCheckIn({answer: true}),
        pregnancyStatus: pregnancy,
      ),
    );

void main() {
  for (final pregnancy in ['none', 'possible', 'confirmed']) {
    test('chest pain or trouble breathing alone, pregnancy $pregnancy', () {
      for (final answer in ['chestPain', 'shortnessOfBreath']) {
        final result = _ticked(answer, pregnancy: pregnancy);
        expect(result.urgency, SafetyUrgency.emergency, reason: answer);
        expect(result.reasons, hasLength(1));
      }
    });
  }

  test('fainting alone asks for care today, and is an emergency when a '
      'pregnancy is possible', () {
    expect(_ticked('pregnancyFainting').urgency, SafetyUrgency.sameDay);
    for (final pregnancy in ['possible', 'confirmed']) {
      expect(
        _ticked('pregnancyFainting', pregnancy: pregnancy).urgency,
        SafetyUrgency.emergency,
      );
    }
  });

  test('shoulder pain alone in a possible pregnancy asks for care today', () {
    expect(
      _ticked('pregnancyShoulderPain', pregnancy: 'possible').urgency,
      SafetyUrgency.sameDay,
    );
  });

  testWidgets('Log offers Fainting to everyone and never stays silent', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      LogScreen(
        log: DailyLog({'date': sampleToday}),
        today: sampleToday,
        openSafety: true,
        onSave: (_) async {},
        onClose: () {},
      ),
      size: const Size(390, 1600),
    );
    await tapOn(tester, find.text('Fainting'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Contact a clinician today'), findsOneWidget);
    await tapOn(tester, find.text('Fainting'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tapOn(tester, find.text('Dizziness'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('No safety rule matched'), findsOneWidget);
    expect(find.textContaining('does not mean a symptom is safe'), findsOne);
  });
}
