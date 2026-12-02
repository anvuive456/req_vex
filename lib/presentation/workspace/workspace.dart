import 'dart:async';
import 'dart:io';

import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../application/collection_import/collection_import.dart';
import '../../application/request_script.dart';
import '../../application/request_transport.dart';
import '../../application/workspace_repository.dart';
import '../../domain/request_collection.dart';
import '../../domain/request_data.dart';
import '../../domain/saved_request.dart';
import '../controls/vex_button.dart';
import '../dialogs/dialog_frame.dart';
import '../dialogs/import_collection_dialog.dart';
import '../dialogs/import_curl_dialog.dart';
import '../dialogs/name_choice.dart';
import '../dialogs/name_dialog.dart';
import '../theme/vex_theme.dart';
import 'empty_panel.dart';
import 'collection_details.dart';
import 'request_composer.dart';
import 'request_panel.dart';
import 'request_tab.dart';
import 'response_panel.dart';
import 'request_work_area.dart';
import 'splitter.dart';
import 'storage_notice.dart';
import 'workspace_footer.dart';
import 'workspace_sidebar.dart';
import 'workspace_tab.dart';
import 'workspace_tab_bar.dart';
import 'workspace_view_model.dart';

part 'workspace_state.dart';

class Workspace extends StatefulWidget {
  const Workspace({
    required this.repository,
    required this.transport,
    required this.importer,
    required this.scriptRunner,
    super.key,
  });

  final WorkspaceRepository repository;
  final RequestTransport transport;
  final CollectionImporter importer;
  final RequestScriptRunner scriptRunner;

  @override
  State<Workspace> createState() => _WorkspaceState();
}
