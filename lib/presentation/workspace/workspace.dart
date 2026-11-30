import 'dart:async';
import 'dart:io';

import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../application/request_failure.dart';
import '../../application/request_failure_kind.dart';
import '../../application/request_transport.dart';
import '../../application/workspace_repository.dart';
import '../../application/workspace_session.dart';
import '../../domain/request_collection.dart';
import '../../domain/request_data.dart';
import '../../domain/response_data.dart';
import '../../domain/saved_request.dart';
import '../controls/vex_button.dart';
import '../dialogs/dialog_frame.dart';
import '../dialogs/name_choice.dart';
import '../dialogs/name_dialog.dart';
import '../theme/vex_theme.dart';
import 'empty_panel.dart';
import 'request_composer.dart';
import 'request_panel.dart';
import 'request_tab.dart';
import 'request_tab_bar.dart';
import 'response_panel.dart';
import 'request_work_area.dart';
import 'storage_notice.dart';
import 'workspace_footer.dart';
import 'workspace_sidebar.dart';

part 'workspace_state.dart';

class Workspace extends StatefulWidget {
  const Workspace({
    required this.repository,
    required this.transport,
    super.key,
  });

  final WorkspaceRepository repository;
  final RequestTransport transport;

  @override
  State<Workspace> createState() => _WorkspaceState();
}
