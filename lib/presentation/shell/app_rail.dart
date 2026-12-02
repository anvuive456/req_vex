import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';

enum AppDestination {
  workspace('Workspace', LucideIcons300.layoutGrid),
  history('History', LucideIcons300.history),
  traffic('Traffic', LucideIcons300.activity);

  const AppDestination(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// The icon rail on the window's leading edge.
class AppRail extends StatelessWidget {
  const AppRail({
    required this.destinations,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  static const width = 48.0;

  final List<AppDestination> destinations;
  final AppDestination? selected;
  final ValueChanged<AppDestination> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    decoration: const BoxDecoration(
      color: VexTheme.canvas,
      border: Border(right: BorderSide(color: VexTheme.line)),
    ),
    child: Column(
      children: [
        for (final (index, destination) in destinations.indexed)
          if (index == 0)
            // The first destination lines up with the 44 px tab strip.
            SizedBox(height: 44, child: Center(child: _button(destination)))
          else
            _button(destination),
      ],
    ),
  );

  Widget _button(AppDestination destination) => VexButton(
    label: destination.label,
    glyph: destination.icon,
    selected: destination == selected,
    onPress: () => onSelect(destination),
  );
}
