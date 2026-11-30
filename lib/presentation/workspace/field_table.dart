import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

class FieldTable extends StatelessWidget {
  const FieldTable({
    super.key,
    required this.nameHeading,
    required this.rowCount,
    required this.rowBuilder,
    required this.empty,
    this.hasActions = false,
    this.findRowIndex,
  });

  final String nameHeading;
  final int rowCount;
  final IndexedWidgetBuilder rowBuilder;
  final Widget empty;
  final bool hasActions;
  final ChildIndexGetter? findRowIndex;

  @override
  Widget build(BuildContext context) {
    final headingStyle = VexTheme.text(
      size: 11,
      weight: FontWeight.w600,
      color: VexTheme.subtle,
    );

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Semantics(header: true, child: Text(label, style: headingStyle)),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: VexTheme.paper,
            border: Border.all(color: VexTheme.tableLine),
            borderRadius: BorderRadius.circular(VexTheme.controlRadius),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: VexTheme.rail,
                child: FieldTableRow(
                  name: heading(nameHeading),
                  value: heading('Value'),
                  action: hasActions ? const SizedBox.shrink() : null,
                ),
              ),
              const _RowDivider(),
              Flexible(
                child: rowCount == 0
                    ? empty
                    : ListView.separated(
                        primary: false,
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: rowCount,
                        itemBuilder: rowBuilder,
                        findItemIndexCallback: findRowIndex,
                        separatorBuilder: (_, _) => const _RowDivider(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FieldTableRow extends StatelessWidget {
  const FieldTableRow({
    super.key,
    required this.name,
    required this.value,
    this.action,
  });

  final Widget name;
  final Widget value;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Table(
    columnWidths: const {2: FixedColumnWidth(40)},
    border: const TableBorder(verticalInside: BorderSide(color: VexTheme.line)),
    children: [
      TableRow(
        children: [
          name,
          value,
          if (action case final trailing?)
            TableCell(
              verticalAlignment: TableCellVerticalAlignment.middle,
              child: Center(child: trailing),
            ),
        ],
      ),
    ],
  );
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 1, child: ColoredBox(color: VexTheme.line));
}
