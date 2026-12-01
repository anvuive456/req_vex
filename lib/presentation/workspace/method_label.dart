import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../domain/request_data.dart';
import '../theme/vex_theme.dart';

class MethodLabel extends StatelessWidget {
  const MethodLabel(this.method, {super.key});

  static const double columnWidth = 48;

  final String method;

  @override
  Widget build(BuildContext context) {
    final normalized = method.toUpperCase();
    if (methods.contains(normalized) ||
        normalized == 'CONNECT' ||
        normalized == 'TRACE') {
      return SvgPicture.asset(
        'assets/http_methods/${normalized.toLowerCase()}.svg',
        width: normalized.length * 6.75,
        height: 12,
        alignment: Alignment.centerLeft,
        semanticsLabel: method,
      );
    }
    return Text(
      method,
      overflow: TextOverflow.ellipsis,
      style: VexTheme.text(
        size: 11,
        code: true,
        color: VexTheme.subtle,
        weight: FontWeight.w500,
      ),
    );
  }
}
