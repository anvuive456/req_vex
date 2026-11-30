import 'package:flutter/widgets.dart';

import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';

class SectionTabs extends StatelessWidget {
  const SectionTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: VexTheme.line)),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: Wrap(
      spacing: 4,
      children: [
        for (var index = 0; index < labels.length; index++)
          VexButton(
            label: labels[index],
            selected: selected == index,
            onPress: () => onSelect(index),
          ),
      ],
    ),
  );
}
