import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../../domain/traffic/traffic_filter.dart';
import '../controls/vex_button.dart';
import '../controls/vex_input.dart';
import '../theme/vex_theme.dart';
import 'traffic_view_model.dart';

/// Filter tabs, or the search field while searching.
class TrafficFilterBar extends StatelessWidget {
  const TrafficFilterBar({required this.model, super.key});

  final TrafficViewModel model;

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: const BoxDecoration(
      color: VexTheme.canvas,
      border: Border(bottom: BorderSide(color: VexTheme.line)),
    ),
    child: Row(
      children: [
        Expanded(
          child: model.searching
              ? VexInput(
                  controller: model.search,
                  label: 'Search requests',
                  hint: 'Search URL, method, application or status',
                  autofocus: true,
                  onChanged: model.searchChanged,
                )
              : SingleChildScrollView(
                  primary: false,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 4,
                    children: [
                      for (final filter in TrafficFilter.values)
                        VexButton(
                          label: filter.label,
                          selected: filter == model.filter,
                          onPress: () => model.selectFilter(filter),
                        ),
                    ],
                  ),
                ),
        ),
        const SizedBox(width: 4),
        VexButton(
          label: model.searching ? 'Close search' : 'Search requests',
          glyph: model.searching ? LucideIcons300.x : LucideIcons300.search,
          onPress: model.toggleSearch,
        ),
      ],
    ),
  );
}
