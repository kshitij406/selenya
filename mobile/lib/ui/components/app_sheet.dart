import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'basics.dart';
import 'icons.dart';

/// Opens a bottom sheet with the shared grip, title and close button.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  // Above the tab bar.
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.clear,
  barrierColor: Colors.black.withValues(alpha: 0.45),
  barrierLabel: 'Close $title',
  constraints: BoxConstraints(
    maxWidth: 580,
    maxHeight: (MediaQuery.sizeOf(context).height * 0.91).clamp(0, 900),
  ),
  builder: (context) => AppSheet(title: title, child: builder(context)),
);

class AppSheet extends StatelessWidget {
  const AppSheet({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    namesRoute: true,
    label: title,
    explicitChildNodes: true,
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.page,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            margin: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              color: AppColors.line,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 8, 15, 7),
            child: Row(
              children: [
                const SizedBox(width: 38),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppText.display(21, tracking: -0.02),
                    ),
                  ),
                ),
                RoundIconButton(
                  icon: IconPaths.close,
                  label: 'Close',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                10,
                20,
                22 +
                    MediaQuery.paddingOf(context).bottom +
                    MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}
