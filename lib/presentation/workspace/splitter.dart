import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

part 'splitter_state.dart';

class Splitter extends StatefulWidget {
  const Splitter({super.key, required this.label, required this.onMove});

  static const double width = 12;

  final String label;

  final ValueChanged<double> onMove;

  @override
  State<Splitter> createState() => _SplitterState();
}
