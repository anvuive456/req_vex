import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

class FieldTable extends StatelessWidget {
  const FieldTable({
    super.key,
    required this.nameHeading,
    required this.rowCount,
    required this.rowBuilder,
    required this.empty,
    this.hasCheckbox = false,
    this.hasActions = false,
    this.typeHeading,
    this.shrinkWrap = false,
    this.findRowIndex,
  });

  final String nameHeading;
  final int rowCount;
  final IndexedWidgetBuilder rowBuilder;
  final Widget empty;
  final bool hasCheckbox;
  final bool hasActions;
  final String? typeHeading;
  final bool shrinkWrap;
  final ChildIndexGetter? findRowIndex;

  @override
  Widget build(BuildContext context) {
    final headingStyle = VexTheme.text(
      size: 12,
      weight: FontWeight.w500,
      color: VexTheme.subtle,
    );

    Widget heading(String label) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: VexTheme.tableCellHorizontalPadding,
        vertical: hasCheckbox ? 4 : 8,
      ),
      child: Semantics(header: true, child: Text(label, style: headingStyle)),
    );

    final body = rowCount == 0
        ? empty
        : ListView.builder(
            primary: false,
            padding: EdgeInsets.zero,
            shrinkWrap: shrinkWrap,
            physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
            itemCount: rowCount,
            itemBuilder: (context, index) {
              final row = rowBuilder(context, index);
              return Column(
                key: row.key,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [row, const _RowDivider()],
              );
            },
            findChildIndexCallback: findRowIndex,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: VexTheme.rail,
          child: FieldTableRow(
            leading: hasCheckbox ? const SizedBox.shrink() : null,
            name: heading(nameHeading),
            type: typeHeading == null ? null : heading(typeHeading!),
            value: heading('Value'),
            action: hasActions ? const SizedBox.shrink() : null,
          ),
        ),
        const _RowDivider(),
        if (shrinkWrap) body else Expanded(child: body),
      ],
    );
  }
}

class FieldTableRow extends StatelessWidget {
  const FieldTableRow({
    super.key,
    required this.name,
    required this.value,
    this.type,
    this.leading,
    this.action,
  });

  final Widget name;
  final Widget value;
  final Widget? type;
  final Widget? leading;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Table(
    columnWidths: {
      if (leading != null) 0: const FixedColumnWidth(32),
      if (type != null) (leading == null ? 1 : 2): const FixedColumnWidth(92),
      (2 + (type == null ? 0 : 1) + (leading == null ? 0 : 1)):
          const FixedColumnWidth(40),
    },
    border: const TableBorder(verticalInside: BorderSide(color: VexTheme.line)),
    children: [
      TableRow(
        children: [
          ?leading,
          name,
          if (type case final typeCell?)
            TableCell(
              verticalAlignment: TableCellVerticalAlignment.middle,
              child: typeCell,
            ),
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
