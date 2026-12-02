part of 'workspace.dart';

class _WorkspaceState extends State<Workspace> {
  static const _navigationWidth = 48.0;

  late final WorkspaceViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = WorkspaceViewModel(
      widget.repository,
      widget.transport,
      widget.importer,
      widget.scriptRunner,
    );
    unawaited(_model.openStore());
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _close(WorkspaceTab tab) async {
    if (tab is RequestTab && tab.dirty) {
      final confirmed = await _confirm(
        'Discard unsaved changes?',
        'Changes to ${tab.title} will be discarded.',
        'Discard',
      );
      if (confirmed != true) return;
    }
    if (mounted) _model.closeTab(tab);
  }

  Future<void> _newCollection() async {
    final choice = await _nameDialog(
      title: 'New collection',
      label: 'Collection name',
      action: 'Create',
    );
    if (mounted && choice != null) await _model.createCollection(choice.name);
  }

  Future<void> _importCollection() async {
    final collection = await showGeneralDialog<ImportedCollection>(
      context: context,
      barrierLabel: 'Cancel',
      barrierDismissible: true,
      barrierColor: VexTheme.shell.withAlpha(0x60),
      pageBuilder: (context, _, _) =>
          ImportCollectionDialog(load: _model.loadCollection),
    );
    if (mounted && collection != null) {
      await _model.importCollection(collection);
    }
  }

  Future<void> _importCurl() async {
    final request = await showGeneralDialog<RequestData>(
      context: context,
      barrierLabel: 'Cancel',
      barrierDismissible: true,
      barrierColor: VexTheme.shell.withAlpha(0x60),
      pageBuilder: (context, _, _) => const ImportCurlDialog(),
    );
    if (mounted && request != null) _model.openRequest(request, unsaved: true);
  }

  Future<bool> _copyCurl(RequestTab tab) async {
    try {
      await Clipboard.setData(ClipboardData(text: _model.curlCommand(tab)));
      return true;
    } on FormatException catch (error) {
      if (mounted) await _curlError(error.message);
      return false;
    } on PlatformException {
      if (mounted) await _curlError('Could not write to the clipboard.');
      return false;
    }
  }

  Future<void> _curlError(String message) => showGeneralDialog<void>(
    context: context,
    barrierLabel: 'Dismiss',
    barrierDismissible: true,
    barrierColor: VexTheme.shell.withAlpha(0x60),
    pageBuilder: (context, _, _) => DialogFrame(
      title: 'Could not copy as cURL',
      children: [
        Text(message, style: VexTheme.text(color: VexTheme.subtle)),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: VexButton(
            label: 'OK',
            primary: true,
            onPress: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    ),
  );

  Future<void> _newFolder(RequestCollection parent) async {
    final choice = await _nameDialog(
      title: 'New folder',
      label: 'Folder name',
      action: 'Create',
    );
    if (mounted && choice != null) {
      await _model.createFolder(parent.id, choice.name);
    }
  }

  Future<void> _deleteCollection(
    RequestCollection collection,
    bool isFolder,
  ) async {
    final kind = isFolder ? 'folder' : 'collection';
    final requestCount = collection.tree.fold(
      0,
      (total, item) => total + item.requests.length,
    );
    final confirmed = await _confirm(
      'Delete $kind?',
      '${collection.name} and its contents will be removed, including $requestCount saved requests.',
      'Delete',
    );
    if (mounted && confirmed == true) {
      await _model.deleteCollection(collection.id);
    }
  }

  Future<void> _deleteSaved(
    RequestCollection collection,
    SavedRequest request,
  ) async {
    final confirmed = await _confirm(
      'Delete saved request?',
      '${request.name} will be removed from ${collection.name}.',
      'Delete',
    );
    if (mounted && confirmed == true) {
      await _model.deleteSaved(collection.id, request.id);
    }
  }

  Future<void> _save(RequestTab tab) async {
    final snapshot = _model.snapshot;
    if (snapshot == null || await _model.updateSaved(tab)) return;
    if (!mounted || !_model.tabs.contains(tab)) return;
    final choice = await _nameDialog(
      title: 'Save request',
      label: 'Request name',
      action: 'Save',
      initial: tab.title == 'Untitled' ? '' : tab.title,
      destinations: snapshot.collections,
    );
    if (mounted && choice != null) {
      await _model.saveNew(
        tab,
        name: choice.name,
        collectionId: choice.destination?.id,
        newCollection: choice.newCollection,
      );
    }
  }

  Future<void> _clearHistory() async {
    final confirmed = await _confirm(
      'Clear request history?',
      'Recent requests will be removed from this device.',
      'Clear',
    );
    if (mounted && confirmed == true) await _model.clearHistory();
  }

  Future<bool?> _confirm(String title, String description, String action) =>
      showGeneralDialog<bool>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Cancel',
        barrierColor: VexTheme.shell.withAlpha(0x60),
        pageBuilder: (context, _, _) => DialogFrame(
          title: title,
          children: [
            Text(description, style: VexTheme.text(color: VexTheme.subtle)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                VexButton(
                  label: 'Cancel',
                  onPress: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 8),
                VexButton(
                  label: action,
                  primary: true,
                  onPress: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
      );

  Future<NameChoice?> _nameDialog({
    required String title,
    required String label,
    required String action,
    String initial = '',
    List<RequestCollection>? destinations,
  }) => showGeneralDialog<NameChoice>(
    context: context,
    barrierLabel: 'Cancel',
    barrierDismissible: true,
    barrierColor: VexTheme.shell.withAlpha(0x60),
    pageBuilder: (context, _, _) => NameDialog(
      title: title,
      label: label,
      action: action,
      initial: initial,
      destinations: destinations,
    ),
  );

  Widget _navigation({required bool compact}) {
    Widget destination(String label, IconData icon, {required bool history}) {
      return VexButton(
        label: label,
        glyph: icon,
        selected:
            _model.sidebarVisible(compact: compact) &&
            _model.showHistory == history,
        onPress: () => _model.navigate(history: history, compact: compact),
      );
    }

    return Container(
      width: _navigationWidth,
      decoration: const BoxDecoration(
        color: VexTheme.canvas,
        border: Border(right: BorderSide(color: VexTheme.line)),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: Center(
              child: destination(
                'Workspace',
                LucideIcons300.layoutGrid,
                history: false,
              ),
            ),
          ),
          destination('History', LucideIcons300.history, history: true),
        ],
      ),
    );
  }

  Widget _sidebar(double width, ValueChanged<double> onResize) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: width,
        child: WorkspaceSidebar(
          model: _model,
          onNewCollection: _newCollection,
          onNewFolder: _newFolder,
          onImportCollection: _importCollection,
          onClearHistory: _clearHistory,
          onDeleteCollection: _deleteCollection,
          onDeleteSaved: _deleteSaved,
        ),
      ),
      Splitter(label: 'Resize sidebar', onMove: onResize),
    ],
  );

  Widget _requestPanel(
    RequestTab tab,
    Map<String, String> variables,
    Set<String> environmentVariables,
  ) => RequestPanel(
    onAddField: (fields) => _model.addField(tab, fields),
    onRemoveField: (fields, field) => _model.removeField(tab, fields, field),
    tab: tab,
    variables: variables,
    environmentVariables: environmentVariables,
    onSelect: (index) => _model.selectRequestSection(tab, index),
    onEdited: () => _model.edit(tab),
  );

  Widget _responsePanel(RequestTab tab) => ResponsePanel(
    tab: tab,
    onSelect: (index) => _model.selectResponseSection(tab, index),
    onFormatSelected: (format) => _model.selectResponseBodyFormat(tab, format),
  );

  Widget _main(WorkspaceTab? active, RequestTab? tab) => Column(
    children: [
      WorkspaceTabBar(
        tabs: _model.tabs,
        active: active,
        onSelect: _model.selectTab,
        onClose: _close,
        onNewRequest: _model.newRequest,
        onImportCurl: _importCurl,
        onCopyCurl: tab == null ? null : () => _copyCurl(tab),
      ),
      if (active == null)
        Expanded(
          child: EmptyPanel(
            title: 'No open tabs',
            detail:
                'Open a collection or request from the sidebar, or start a new request',
            action: VexButton(
              label: 'New request',
              glyph: LucideIcons300.plus,
              primary: true,
              onPress: _model.newRequest,
              child: const Text('New request'),
            ),
          ),
        )
      else
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (final details in _model.tabs.whereType<CollectionTab>())
                Visibility(
                  key: ObjectKey(details),
                  visible: identical(details, active),
                  maintainState: true,
                  child: CollectionDetails(
                    collection: details.collection,
                    onEdited: () => _model.editCollection(details),
                    onSave: (name, settings) =>
                        _model.saveCollectionSettings(details, name, settings),
                  ),
                ),
              if (tab != null) _requestContent(tab),
            ],
          ),
        ),
    ],
  );

  Widget _requestContent(RequestTab tab) {
    final (values: variables, :environmentNames) = _model.requestVariables(tab);
    return Column(
      key: ObjectKey(tab),
      children: [
        RequestComposer(
          tab: tab,
          variables: variables,
          onMethodChanged: (method) => _model.changeMethod(tab, method),
          onEdited: () => _model.edit(tab),
          onSend: () => _model.send(tab),
          onCancel: () => _model.cancel(tab),
          onSave: _model.snapshot == null ? null : () => _save(tab),
        ),
        Expanded(
          child: RequestWorkArea(
            request: _requestPanel(tab, variables, environmentNames),
            response: _responsePanel(tab),
            responseVisible: _model.responseVisible,
            showResponse: tab.showResponse,
            split: _model.split,
            onPaneSelected: (index) => _model.selectPane(tab, index),
            onSplitChanged: _model.changeSplit,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => _buildWorkspace(),
  );

  Widget _buildWorkspace() {
    final meta = Platform.isMacOS;
    final active = _model.activeTab;
    final tab = active is RequestTab ? active : null;
    return CallbackShortcuts(
      bindings: {
        SingleActivator(LogicalKeyboardKey.keyN, meta: meta, control: !meta):
            _model.newRequest,
        SingleActivator(
          LogicalKeyboardKey.keyS,
          meta: meta,
          control: !meta,
        ): () {
          if (tab != null) unawaited(_save(tab));
        },
        SingleActivator(
          LogicalKeyboardKey.enter,
          meta: meta,
          control: !meta,
        ): () {
          if (tab != null) unawaited(_model.send(tab));
        },
        SingleActivator(
          LogicalKeyboardKey.keyW,
          meta: meta,
          control: !meta,
        ): () {
          if (active != null) unawaited(_close(active));
        },
      },
      child: Focus(
        autofocus: true,
        child: ColoredBox(
          color: VexTheme.canvas,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 760;
              final sidebarVisible = _model.sidebarVisible(compact: compact);
              final remainingWidth = compact ? 24 : 360;
              final maxSidebarWidth =
                  (constraints.maxWidth -
                          _navigationWidth -
                          Splitter.width -
                          remainingWidth)
                      .clamp(0.0, 420.0);
              final minSidebarWidth = 180.0.clamp(0.0, maxSidebarWidth);
              double limitWidth(double width) =>
                  width.clamp(minSidebarWidth, maxSidebarWidth);
              final sidebarWidth = limitWidth(_model.sidebarWidth);
              final sidebar = sidebarVisible
                  ? _sidebar(
                      sidebarWidth,
                      (delta) => _model.changeSidebarWidth(
                        limitWidth(limitWidth(_model.sidebarWidth) + delta),
                      ),
                    )
                  : null;
              return Column(
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _navigation(compact: compact),
                        if (!compact && sidebar != null) sidebar,
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _main(active, tab),
                              if (compact && sidebar != null) ...[
                                Positioned.fill(
                                  child: GestureDetector(
                                    onTap: _model.dismissSidebar,
                                    child: ColoredBox(
                                      color: VexTheme.shell.withAlpha(0x30),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  bottom: 0,
                                  child: sidebar,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_model.writeError != null)
                    StorageNotice(
                      message: _model.writeError!,
                      retry: _model.persist,
                    ),
                  WorkspaceFooter(
                    sidebarVisible: sidebarVisible,
                    responseVisible: _model.responseVisible,
                    onToggleSidebar: () =>
                        _model.toggleSidebar(compact: compact),
                    onToggleResponse: tab == null
                        ? null
                        : _model.toggleResponse,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
