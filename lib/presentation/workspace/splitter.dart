import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/vex_theme.dart';

part 'splitter_state.dart';

class Splitter extends StatefulWidget {
  const Splitter({super.key, required this.onMove});

  final ValueChanged<double> onMove;

  @override
  State<Splitter> createState() => _SplitterState();
}
