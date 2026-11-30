import 'package:flutter/widgets.dart';

import 'empty_panel.dart';
import 'section_tabs.dart';
import 'splitter.dart';

class RequestWorkArea extends StatelessWidget {
  const RequestWorkArea({
    required this.request,
    required this.response,
    required this.requestVisible,
    required this.responseVisible,
    required this.showResponse,
    required this.split,
    required this.onPaneSelected,
    required this.onSplitChanged,
    super.key,
  });

  final Widget request;
  final Widget response;
  final bool requestVisible;
  final bool responseVisible;
  final bool showResponse;
  final double split;
  final ValueChanged<int> onPaneSelected;
  final ValueChanged<double> onSplitChanged;

  @override
  Widget build(BuildContext context) {
    if (!requestVisible && !responseVisible) {
      return const EmptyPanel(
        title: 'Both panes are hidden',
        detail: 'Select Request or Response in the footer',
      );
    }
    if (!requestVisible) return response;
    if (!responseVisible) return request;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(
            children: [
              SectionTabs(
                labels: const ['Request', 'Response'],
                selected: showResponse ? 1 : 0,
                onSelect: onPaneSelected,
              ),
              Expanded(child: showResponse ? response : request),
            ],
          );
        }
        final available = constraints.maxWidth - 12;
        final minimum = 296 / available;
        final visibleSplit = split.clamp(minimum, 1 - minimum);
        return Row(
          children: [
            SizedBox(width: available * visibleSplit, child: request),
            Splitter(
              onMove: (delta) => onSplitChanged(
                (visibleSplit + delta / available).clamp(minimum, 1 - minimum),
              ),
            ),
            Expanded(child: response),
          ],
        );
      },
    );
  }
}
