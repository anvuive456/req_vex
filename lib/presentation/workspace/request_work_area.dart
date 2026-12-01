import 'package:flutter/widgets.dart';

import 'section_tabs.dart';
import 'splitter.dart';

class RequestWorkArea extends StatelessWidget {
  const RequestWorkArea({
    required this.request,
    required this.response,
    required this.responseVisible,
    required this.showResponse,
    required this.split,
    required this.onPaneSelected,
    required this.onSplitChanged,
    super.key,
  });

  final Widget request;
  final Widget response;
  final bool responseVisible;
  final bool showResponse;
  final double split;
  final ValueChanged<int> onPaneSelected;
  final ValueChanged<double> onSplitChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 680) {
        return Column(
          children: [
            if (responseVisible)
              SectionTabs(
                labels: const ['Request', 'Response'],
                selected: showResponse ? 1 : 0,
                onSelect: onPaneSelected,
              ),
            Expanded(
              child: responseVisible && showResponse ? response : request,
            ),
          ],
        );
      }

      final available =
          constraints.maxWidth - (responseVisible ? Splitter.width : 0);
      final minimum = 296 / available;
      final visibleSplit = split.clamp(minimum, 1 - minimum);
      return Row(
        children: [
          SizedBox(
            width: responseVisible ? available * visibleSplit : available,
            child: request,
          ),
          if (responseVisible) ...[
            Splitter(
              label: 'Resize request and response panes',
              onMove: (delta) => onSplitChanged(
                (visibleSplit + delta / available).clamp(minimum, 1 - minimum),
              ),
            ),
            Expanded(child: response),
          ],
        ],
      );
    },
  );
}
