import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'basics.dart';
import 'icons.dart';

enum AppTab {
  today('Today', IconPaths.today),
  insights('Insights', IconPaths.insights),
  graphs('Trends', IconPaths.trends),
  settings('Settings', IconPaths.settings);

  const AppTab(this.label, this.icon);
  final String label;
  final String icon;
}

class AppTabBar extends StatelessWidget {
  const AppTabBar({super.key, required this.active, required this.onSelect});
  final AppTab active;

  /// Also called for the active tab, so the page can scroll to the top.
  final ValueChanged<AppTab> onSelect;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          14,
          7,
          14,
          7 + MediaQuery.paddingOf(context).bottom,
        ),
        decoration: const BoxDecoration(
          color: Color(0xDBFBF7F0),
          border: Border(top: BorderSide(color: Color(0x12523941))),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppLayout.contentWidth),
            child: Row(
              children: [
                for (final tab in AppTab.values)
                  Expanded(
                    child: _TabItem(
                      tab: tab,
                      active: tab == active,
                      onTap: () => onSelect(tab),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.active,
    required this.onTap,
  });
  final AppTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.rose700 : AppColors.ink500;
    return Pressable(
      onTap: onTap,
      scale: 0.94,
      label: tab.label,
      selected: active,
      excludeChildSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 36,
                  height: 32,
                  alignment: Alignment.center,
                  transform: Matrix4.translationValues(0, active ? -2 : 0, 0),
                  decoration: BoxDecoration(
                    color: active ? AppColors.rose100 : null,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: LineIcon(tab.icon, color: color),
                ),
                Text(
                  tab.label,
                  maxLines: 1,
                  style: AppText.sans(
                    9,
                    weight: 750,
                    color: color,
                    tracking: 0.01,
                  ),
                ),
              ],
            ),
            if (active)
              const Positioned(
                bottom: 3,
                child: CircleAvatar(
                  radius: 2,
                  backgroundColor: AppColors.rose500,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
