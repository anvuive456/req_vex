import 'package:flutter/widgets.dart';

import 'vex_menu.dart';

Future<String?> chooseMenu(
  BuildContext context,
  List<String> items,
  String current, {
  Widget Function(String item)? itemBuilder,
}) {
  final box = context.findRenderObject()! as RenderBox;
  return showVexMenu(
    context: context,
    position: box.localToGlobal(Offset(0, box.size.height + 5)),
    width: box.size.width.clamp(122.0, 230.0),
    items: [
      for (final item in items)
        VexMenuItem(
          label: item,
          value: item,
          selected: item == current,
          child: itemBuilder?.call(item),
        ),
    ],
  );
}
