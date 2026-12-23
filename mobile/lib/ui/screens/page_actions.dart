import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../data/crypto.dart' show DecryptionFailed;
import '../../data/relay.dart';
import '../../data/transfer.dart';
import '../design/haptics.dart';
import '../design/note.dart';

/// Runs what the buttons of a settings page do, one at a time, and says how it
/// went. [failure] is the message when the cause is not known. Errors are never
/// shown or logged as they are, because they could hold health data.
mixin PageActions<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;

  void say(String message) {
    if (mounted) showNote(context, message);
  }

  String _failed(String message) {
    if (mounted) Haptics.error(context);
    return message;
  }

  /// With [celebrates] a good end is felt too: a backup or an import.
  Future<void> run(
    Future<String?> Function() action, {
    required String failure,
    bool celebrates = false,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    String? message;
    try {
      message = await action();
      if (celebrates && message != null && mounted) Haptics.saved(context);
    } on RelayException catch (error) {
      message = _failed(error.message);
    } on DecryptionFailed catch (error) {
      message = _failed('$error');
    } on ImportDeclined {
      message = 'Nothing was imported.';
    } on FormatException catch (error) {
      message = _failed(error.message);
    } on Object {
      message = _failed(failure);
    }
    if (mounted) setState(() => busy = false);
    if (message != null) say(message);
  }

  /// For what may not change while the phone shows someone else's data.
  Future<void> runEdit(
    Future<String?> Function() action, {
    required String failure,
  }) async => ref.read(partnerViewProvider).active
      ? say(partnerReadOnlyText)
      : run(action, failure: failure);
}
