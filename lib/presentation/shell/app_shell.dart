import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../application/collection_import/collection_import.dart';
import '../../application/request_runner.dart';
import '../../application/request_script.dart';
import '../../application/request_transport.dart';
import '../../application/traffic/traffic_services.dart';
import '../../application/workspace_repository.dart';
import '../theme/vex_theme.dart';
import '../traffic/traffic_panel.dart';
import '../traffic/traffic_view_model.dart';
import '../workspace/request_tab.dart';
import '../workspace/storage_notice.dart';
import '../workspace/workspace.dart';
import '../workspace/workspace_actions.dart';
import '../workspace/workspace_footer.dart';
import '../workspace/workspace_layout.dart';
import '../workspace/workspace_shortcuts.dart';
import '../workspace/workspace_view_model.dart';
import 'app_rail.dart';

enum AppSection { workspace, traffic }

/// Owns the screen models and switches between Workspace and Traffic.
class AppShell extends StatefulWidget {
  const AppShell({
    required this.repository,
    required this.transport,
    required this.importer,
    required this.scriptRunner,
    required this.traffic,
    this.trafficModel,
    super.key,
  });

  final WorkspaceRepository repository;
  final RequestTransport transport;
  final CollectionImporter importer;
  final RequestScriptRunner scriptRunner;
  final TrafficServices traffic;
  final TrafficViewModel? trafficModel;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _layout = WorkspaceLayout();
  late final _workspace = WorkspaceViewModel(
    widget.repository,
    RequestRunner(widget.transport, widget.scriptRunner),
    widget.importer,
    _layout,
  );
  late final _actions = WorkspaceActions(_workspace);
  late final _traffic = widget.trafficModel ?? TrafficViewModel(widget.traffic);
  AppSection _section = AppSection.workspace;

  @override
  void initState() {
    super.initState();
    unawaited(_workspace.openStore());
  }

  @override
  void dispose() {
    _workspace.dispose();
    _layout.dispose();
    _traffic.dispose();
    super.dispose();
  }

  void _navigate(AppDestination destination, {required bool compact}) {
    if (destination == AppDestination.traffic) {
      setState(() => _section = AppSection.traffic);
      return;
    }
    setState(() => _section = AppSection.workspace);
    _workspace.showList(history: destination == AppDestination.history);
    _layout.showSidebar(compact: compact);
  }

  AppDestination? _selected({required bool compact}) {
    if (_section == AppSection.traffic) return AppDestination.traffic;
    if (!_layout.sidebarVisible(compact: compact)) return null;
    return _workspace.showHistory
        ? AppDestination.history
        : AppDestination.workspace;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_workspace, _layout]),
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) =>
          _shell(compact: constraints.maxWidth < WorkspaceLayout.compactWidth),
    ),
  );

  Widget _shell({required bool compact}) {
    final showingWorkspace = _section == AppSection.workspace;
    final writeError = _workspace.writeError;
    return WorkspaceShortcuts(
      actions: _actions,
      enabled: showingWorkspace,
      child: Focus(
        autofocus: true,
        child: ColoredBox(
          color: VexTheme.canvas,
          child: Column(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppRail(
                      destinations: AppDestination.values,
                      selected: _selected(compact: compact),
                      onSelect: (destination) =>
                          _navigate(destination, compact: compact),
                    ),
                    Expanded(
                      child: IndexedStack(
                        index: _section.index,
                        sizing: StackFit.expand,
                        children: [
                          Workspace(
                            model: _workspace,
                            actions: _actions,
                            compact: compact,
                          ),
                          TrafficPanel(model: _traffic),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (writeError != null)
                StorageNotice(message: writeError, retry: _workspace.persist),
              Offstage(
                offstage: !showingWorkspace,
                child: WorkspaceFooter(
                  sidebarVisible: _layout.sidebarVisible(compact: compact),
                  responseVisible: _layout.responseVisible,
                  onToggleSidebar: () =>
                      _layout.toggleSidebar(compact: compact),
                  onToggleResponse: _workspace.activeTab is RequestTab
                      ? _layout.toggleResponse
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
