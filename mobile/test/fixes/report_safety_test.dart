import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/ui/screens/cycle_report_document.dart';

import '../support/app.dart';
import 'support.dart';

const _ectopicSigns = {
  'flow': 'medium',
  'safetyCheckIn': {
    'pregnancyVaginalBleeding': true,
    'pregnancyShoulderPain': true,
  },
};

void main() {
  group('11. reports know about a possible pregnancy', () {
    test('Cycle report', () {
      final data = CycleReportData(
        [
          day('2026-07-08', {'pregnancyTest': 'positive'}),
          day('2026-07-10', _ectopicSigns),
        ],
        const [],
        '2026-07-15',
        profileWith(),
      );
      expect(data.flagged.single.$1, '2026-07-10');
      expect(data.highestSafety!.urgency, SafetyUrgency.emergency);
    });

    testApp('Cycles lists the day as an emergency', (app) async {
      await app.seed(
        settings: onboarded,
        logs: [
          {'date': '2026-07-08', 'pregnancyTest': 'positive'},
          {'date': '2026-07-10', ..._ectopicSigns},
        ],
      );
      await app.start();
      await app.tap(find.text('Cycles'));
      expect(find.textContaining('Seek emergency care now'), findsWidgets);
    });
  });
}
