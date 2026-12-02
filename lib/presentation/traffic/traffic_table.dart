import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../domain/traffic/captured_request.dart';
import '../theme/vex_theme.dart';
import '../workspace/method_label.dart';
import '../workspace/rail_note.dart';
import '../workspace/status_dot.dart';
import 'app_icon.dart';
import 'traffic_column.dart';

/// Captured requests in a table with a pinned heading that scrolls in both
/// directions.
class TrafficTable extends StatefulWidget {
  const TrafficTable({
    required this.requests,
    required this.selectedId,
    required this.iconFor,
    required this.onSelect,
    super.key,
  });

  static const minWidth = 820.0;
  static const headingHeight = 32.0;
  static const rowHeight = 32.0;
  static const _dotWidth = 24.0;

  final List<CapturedRequest> requests;
  final String? selectedId;
  final Uint8List? Function(String app) iconFor;
  final ValueChanged<String> onSelect;

  @override
  State<TrafficTable> createState() => _TrafficTableState();
}

class _TrafficTableState extends State<TrafficTable> {
  final _horizontal = ScrollController();
  final _vertical = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.requests.isEmpty) {
      return const RailNote('Captured requests appear here');
    }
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
            pinnedRowCount: 1,
            columnCount: TrafficColumn.values.length + 1,
            rowCount: widget.requests.length + 1,
            columnBuilder: _column,
            rowBuilder: _row,
            cellBuilder: _cell,
          ),
        ),
      ),
    );
  }

  /// Column 0 holds the response dot; the rest follow [TrafficColumn].
  TableSpan _column(int index) {
    if (index == 0) {
      return const TableSpan(
        extent: FixedTableSpanExtent(TrafficTable._dotWidth),
      );
    }
    final share = TrafficColumn.values[index - 1].share;
    const dataMinWidth = TrafficTable.minWidth - TrafficTable._dotWidth;
    return TableSpan(
      // Fill the viewport, but never shrink below the minimum table width.
      extent: MaxTableSpanExtent(
        FixedTableSpanExtent(dataMinWidth * share),
        CombiningTableSpanExtent(
          FractionalTableSpanExtent(share),
          FixedTableSpanExtent(TrafficTable._dotWidth * share),
          (fraction, dot) => fraction - dot,
        ),
      ),
      foregroundDecoration: index == 1
          ? null
          : const TableSpanDecoration(
              border: TableSpanBorder(
                leading: BorderSide(color: VexTheme.line),
              ),
            ),
    );
  }

  TableSpan _row(int index) {
    const divider = TableSpanBorder(trailing: BorderSide(color: VexTheme.line));
    if (index == 0) {
      return const TableSpan(
        extent: FixedTableSpanExtent(TrafficTable.headingHeight),
        backgroundDecoration: TableSpanDecoration(
          color: VexTheme.rail,
          border: divider,
        ),
      );
    }
    final request = widget.requests[index - 1];
    final selected = request.id == widget.selectedId;
    return TableSpan(
      extent: const FixedTableSpanExtent(TrafficTable.rowHeight),
      cursor: SystemMouseCursors.click,
      backgroundDecoration: TableSpanDecoration(
        color: selected ? VexTheme.active : VexTheme.paper,
        border: divider,
      ),
      recognizerFactories: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (recognizer) =>
                  recognizer.onTap = () => widget.onSelect(request.id),
            ),
      },
    );
  }

  TableViewCell _cell(BuildContext context, TableVicinity vicinity) {
    final column = vicinity.column == 0
        ? null
        : TrafficColumn.values[vicinity.column - 1];
    if (vicinity.row == 0) {
      return TableViewCell(child: _Heading(column?.title ?? ''));
    }
    final request = widget.requests[vicinity.row - 1];
    return TableViewCell(
      child: switch (column) {
        null => Center(
          child: StatusDot(
            request.hasResponse ? VexTheme.success : VexTheme.line,
          ),
        ),
        TrafficColumn.method => _Padded(MethodLabel(request.method)),
        TrafficColumn.application => _Padded(
          Row(
            children: [
              AppIcon(widget.iconFor(request.app)),
              const SizedBox(width: 6),
              Flexible(child: _CellText(column.text(request), column: column)),
            ],
          ),
        ),
        TrafficColumn.status => _Padded(
          _CellText(
            column.text(request),
            column: column,
            color: VexTheme.httpStatus(request.statusCode ?? 0),
          ),
        ),
        final column => _Padded(
          _CellText(column.text(request), column: column),
        ),
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => _Padded(
    Semantics(
      header: true,
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: VexTheme.text(
          size: 12,
          weight: FontWeight.w500,
          color: VexTheme.subtle,
        ),
      ),
    ),
  );
}

class _Padded extends StatelessWidget {
  const _Padded(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: VexTheme.tableCellHorizontalPadding,
    ),
    child: Align(alignment: Alignment.centerLeft, child: child),
  );
}

class _CellText extends StatelessWidget {
  const _CellText(this.value, {required this.column, this.color});

  final String value;
  final TrafficColumn column;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    value,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: VexTheme.text(
      size: 12,
      code: column.monospace,
      color: color ?? VexTheme.ink,
    ),
  );
}
