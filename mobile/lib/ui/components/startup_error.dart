import 'package:material_ui/material_ui.dart';

import '../../data/health_store.dart';
import '../../data/legacy_migration.dart';
import '../../domain/setting_keys.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/mark.dart';
import '../design/tokens.dart';

/// Shown when the app cannot open its data. Nothing is ever deleted here.
class StartupErrorScreen extends StatelessWidget {
  const StartupErrorScreen({
    super.key,
    required this.error,
    required this.onRetry,
    required this.onLeaveOut,
  });
  final Object error;
  final VoidCallback onRetry;
  final ValueChanged<List<UnreadableRecord>> onLeaveOut;

  List<UnreadableRecord> get _leaveOut => switch (error) {
    LegacyMigrationFailed(:final canLeaveOut) => canLeaveOut,
    _ => const [],
  };

  bool get _pinLost => _leaveOut.any(
    (record) =>
        record.kind == RecordKind.settings &&
        (record.id == SK.pinHash || record.id == SK.pinSalt),
  );

  bool get _moving => error is LegacyMigrationFailed;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DesignPage(
      plain: true,
      top: 32,
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: SelenyaMark(size: 56),
        ),
        PageHeader(
          above: 'Startup interrupted',
          title: _moving
              ? 'Your data hasn’t moved yet.'
              : 'Selenya couldn’t open.',
          wraps: true,
        ),
        DesignCard(
          child: Text(
            _moving
                ? 'This version could not copy your health data from the '
                      'previous one. Nothing was deleted: it is all still on '
                      'this phone. Please don’t uninstall Selenya or clear its '
                      'storage, because that would delete it. Try again and, '
                      'if this keeps happening, share the technical detail '
                      'below.'
                : 'Your local health data has not been deleted. Reload the '
                      'app and, if this keeps happening, share the technical '
                      'detail below.',
          ),
        ),
        PillButton(
          _moving ? 'Try again' : 'Reload Selenya',
          look: ButtonLook.dark,
          onTap: onRetry,
        ),
        if (_leaveOut.isNotEmpty) ...[
          DesignCard(
            child: Text(
              '${describeUnreadable(_leaveOut)}\n\n'
              'You can open Selenya without '
              '${_leaveOut.length == 1 ? 'it' : 'them'}. Everything else is '
              'moved. The old copy stays on this phone, and Backup and export '
              'on You lets you try again later.'
              '${_pinLost ? '\n\nYour PIN is among them, so the lock will be off until it is recovered or you set a new one.' : ''}',
            ),
          ),
          PillButton(
            'Continue without ${_leaveOut.length} '
            '${_leaveOut.length == 1 ? 'record' : 'records'}',
            look: ButtonLook.plain,
            onTap: () => onLeaveOut(_leaveOut),
          ),
        ],
        DesignCard(
          title: 'Technical detail',
          // Only the type: an error's own text could hold user data.
          child: SelectableText(
            error is DatabaseKeyMissing || _moving
                ? '$error'
                : '${error.runtimeType}',
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        ),
      ],
    ),
  );
}
