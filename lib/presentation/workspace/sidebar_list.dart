import 'package:flutter/widgets.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../theme/vex_theme.dart';

/// One row of a [SidebarList].
///
/// [label] and [leading] estimate the row's width so the list can scroll
/// horizontally when a label is wider than the sidebar.
typedef SidebarRow = ({
  String label,
  double leading,
  double height,
  Widget Function() build,
});

/// A lazily built sidebar list that scrolls in both directions.
class SidebarList extends StatefulWidget {
  const SidebarList({required this.rows, super.key});

  final List<SidebarRow> rows;

  @override
  State<SidebarList> createState() => _SidebarListState();
}

class _SidebarListState extends State<SidebarList> {
  final _horizontal = ScrollController();
  final _vertical = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  double _contentWidth(BuildContext context) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    final style = VexTheme.text(size: 12, weight: FontWeight.w500);
    var width = 0.0;
    for (final row in widget.rows) {
      painter.text = TextSpan(text: row.label, style: style);
      painter.layout();
      final rowWidth = row.leading + painter.width.ceilToDouble();
      if (rowWidth > width) width = rowWidth;
    }
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final width = _contentWidth(context);
    return RawScrollbar(
      controller: _vertical,
      thumbColor: VexTheme.subtle,
      notificationPredicate: (notification) =>
          notification.metrics.axis == Axis.vertical,
      child: RawScrollbar(
        controller: _horizontal,
        thumbColor: VexTheme.subtle,
        notificationPredicate: (notification) =>
            notification.metrics.axis == Axis.horizontal,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: TableView.builder(
            primary: false,
            horizontalDetails: ScrollableDetails.horizontal(
              controller: _horizontal,
            ),
            verticalDetails: ScrollableDetails.vertical(controller: _vertical),
            diagonalDragBehavior: DiagonalDragBehavior.free,
            columnCount: 1,
            rowCount: widget.rows.length,
            columnBuilder: (_) => TableSpan(
              extent: MaxTableSpanExtent(
                FixedTableSpanExtent(width),
                const RemainingTableSpanExtent(),
              ),
            ),
            rowBuilder: (index) => TableSpan(
              extent: FixedTableSpanExtent(widget.rows[index].height),
              padding: TableSpanPadding(
                trailing: index == widget.rows.length - 1 ? 12 : 0,
              ),
            ),
            cellBuilder: (_, vicinity) =>
                TableViewCell(child: widget.rows[vicinity.row].build()),
          ),
        ),
      ),
    );
  }
}
