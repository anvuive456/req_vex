part of 'workspace.dart';

class _WorkspaceState extends State<Workspace> {
  final _tabs = [RequestTab(const RequestData())];
  final _expanded = <String>{};
  final _search = TextEditingController();
  WorkspaceSession? _session;
  String? _storageError;
  String? _writeError;
  bool _history = false;
  bool _narrowSidebarOpen = false;
  bool _requestVisible = true;
  bool _responseVisible = true;
  int _active = 0;
  double _split = 0.5;

  RequestTab? get _tab => _tabs.isEmpty ? null : _tabs[_active];

  @override
  void initState() {
    super.initState();
    unawaited(_openStore());
  }

  @override
  void dispose() {
    _search.dispose();
    for (final tab in _tabs) {
      tab.dispose();
    }
    super.dispose();
  }

  Future<void> _openStore() async {
    setState(() => _storageError = null);
    try {
      final session = await WorkspaceSession.open(widget.repository);
      if (!mounted) return;
      setState(() {
        _session = session;
        _expanded.addAll(session.snapshot.collections.map((item) => item.id));
      });
    } catch (_) {
      if (mounted) {
        setState(() => _storageError = 'Local storage could not be opened.');
      }
    }
  }

  Future<void> _persist() async {
    try {
      await _session?.persist();
      if (mounted && _writeError != null) setState(() => _writeError = null);
    } catch (_) {
      if (mounted) {
        setState(
          () => _writeError = 'Workspace changes could not be written to disk.',
        );
      }
    }
  }

  void _open(RequestData data, {SavedRequest? saved}) {
    setState(() {
      final existing = saved == null
          ? -1
          : _tabs.indexWhere((tab) => tab.savedId == saved.id);
      if (existing >= 0) {
        _active = existing;
      } else {
        _tabs.add(RequestTab(data, savedId: saved?.id, name: saved?.name));
        _active = _tabs.length - 1;
      }
      _narrowSidebarOpen = false;
    });
  }

  void _newRequest() => _open(const RequestData());

  void _edited(RequestTab tab) => setState(() {
    tab.dirty = true;
    if (tab.operation == null) tab.error = null;
  });

  Future<void> _close(RequestTab tab) async {
    if (tab.dirty) {
      final ok = await _confirm(
        'Discard unsaved changes?',
        'Changes to ${tab.title} will be discarded.',
        'Discard',
      );
      if (ok != true) return;
    }
    if (!mounted || !_tabs.contains(tab)) return;
    setState(() {
      final index = _tabs.indexOf(tab);
      _tabs.removeAt(index);
      if (index < _active || _active >= _tabs.length) {
        _active = math.max(0, _active - 1);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => tab.dispose());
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

  Future<void> _newCollection() async {
    final session = _session;
    if (session == null) return;
    final choice = await _nameDialog(
      title: 'New collection',
      label: 'Collection name',
      action: 'Create',
    );
    if (!mounted || choice == null) return;
    setState(() {
      final collection = session.createCollection(choice.name);
      _expanded.add(collection.id);
      _history = false;
      _search.clear();
    });
    await _persist();
  }

  Future<void> _deleteCollection(RequestCollection collection) async {
    final confirmed = await _confirm(
      'Delete collection?',
      'The collection and its ${collection.requests.length} saved requests will be removed.',
      'Delete',
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      _session?.deleteCollection(collection.id);
      _expanded.remove(collection.id);
      for (final item in collection.requests) {
        _detach(item.id);
      }
    });
    await _persist();
  }

  void _detach(String id) {
    for (final tab in _tabs.where((tab) => tab.savedId == id)) {
      tab.savedId = null;
      tab.dirty = true;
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
    if (!mounted || confirmed != true) return;
    setState(() {
      _session?.deleteRequest(collection.id, request.id);
      _detach(request.id);
    });
    await _persist();
  }

  Future<void> _save(RequestTab tab) async {
    final session = _session;
    if (session == null) return;
    if (session.updateRequest(tab.savedId, tab.data)) {
      setState(() => tab.dirty = false);
      await _persist();
      return;
    }

    final choice = await _nameDialog(
      title: 'Save request',
      label: 'Request name',
      action: 'Save',
      initial: tab.title == 'Untitled' ? '' : tab.title,
      destinations: session.snapshot.collections,
    );
    if (!mounted || choice == null || !_tabs.contains(tab)) return;
    setState(() {
      final collection =
          choice.destination ?? session.createCollection(choice.newCollection!);
      final saved = session.addRequest(collection.id, choice.name, tab.data);
      _expanded.add(collection.id);
      _history = false;
      _search.clear();
      tab.savedId = saved.id;
      tab.name = saved.name;
      tab.dirty = false;
    });
    await _persist();
  }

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

  Future<void> _send(RequestTab tab) async {
    if (tab.operation != null) return;
    final data = tab.data;
    try {
      data.uri;
    } on FormatException catch (error) {
      setState(() {
        tab.error = error.message;
        tab.response = null;
        tab.showResponse = true;
      });
      return;
    }

    final started = DateTime.now();
    final operation = widget.transport.start(data);
    setState(() {
      tab.operation = operation;
      tab.response = null;
      tab.error = null;
      tab.copied = false;
      tab.showResponse = true;
      tab.responseSection = 0;
    });

    ResponseData? response;
    String? error;
    try {
      response = await operation.response;
    } on RequestFailure catch (failure) {
      error = switch (failure.kind) {
        RequestFailureKind.timeout =>
          'The server did not finish responding within 30 seconds.',
        RequestFailureKind.tls =>
          'The TLS handshake failed. Check the server certificate.',
        RequestFailureKind.connection => 'Connection failed. ${failure.detail}',
        RequestFailureKind.invalid => failure.detail,
        RequestFailureKind.unknown => 'Request failed. ${failure.detail}',
      };
    } catch (exception) {
      error = 'Request failed. $exception';
    }
    if (!mounted || !_tabs.contains(tab) || tab.operation != operation) return;
    setState(() {
      tab.operation = null;
      tab.response = response;
      tab.error = error;
      _session?.recordExchange(data, started, response?.status);
    });
    await _persist();
  }

  void _cancel(RequestTab tab) {
    tab.operation?.cancel();
    setState(() {
      tab.operation = null;
      tab.error = 'Request canceled.';
    });
  }

  Future<void> _copy(RequestTab tab) async {
    final response = tab.response;
    if (response == null) return;
    final text = tab.responseSection == 0
        ? response.body
        : response.headers
              .map((item) => '${item.name}: ${item.value}')
              .join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted && _tabs.contains(tab) && tab.response == response) {
      setState(() => tab.copied = true);
    }
  }

  Future<void> _clearHistory() async {
    final ok = await _confirm(
      'Clear request history?',
      'Recent requests will be removed from this device.',
      'Clear',
    );
    if (!mounted || ok != true) return;
    setState(() => _session?.clearHistory());
    await _persist();
  }

  Widget _navigation({required bool compact}) {
    Widget destination(String label, IconData icon, {required bool history}) {
      return RawTooltip(
        semanticsTooltip: null,
        hoverDelay: const Duration(milliseconds: 400),
        tooltipBuilder: (context, animation) => DecoratedBox(
          decoration: BoxDecoration(
            color: VexTheme.shell,
            borderRadius: BorderRadius.circular(VexTheme.controlRadius),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(label, style: VexTheme.text(color: VexTheme.shellText)),
          ),
        ),
        child: VexButton(
          label: label,
          glyph: icon,
          selected: (!compact || _narrowSidebarOpen) && _history == history,
          onPress: () => setState(() {
            if (_history != history) _search.clear();
            _history = history;
            _narrowSidebarOpen = compact;
          }),
        ),
      );
    }

    return Container(
      width: 48,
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

  Widget _sidebar() => WorkspaceSidebar(
    snapshot: _session?.snapshot,
    search: _search,
    showHistory: _history,
    expanded: _expanded,
    selectedRequestId: _tab?.savedId,
    storageError: _storageError,
    onFilterChanged: () => setState(() {}),
    onNewCollection: _newCollection,
    onClearHistory: _clearHistory,
    onRetry: _openStore,
    onToggleCollection: (id) => setState(() {
      if (!_expanded.remove(id)) _expanded.add(id);
    }),
    onDeleteCollection: _deleteCollection,
    onDeleteSaved: _deleteSaved,
    onOpenSaved: (item) => _open(item.request, saved: item),
    onOpenHistory: _open,
  );

  Widget _requestPanel(RequestTab tab) => RequestPanel(
    tab: tab,
    onSelect: (index) => setState(() => tab.requestSection = index),
    onEdited: () => _edited(tab),
  );

  Widget _responsePanel(RequestTab tab) => ResponsePanel(
    tab: tab,
    onSelect: (index) => setState(() {
      tab.responseSection = index;
      tab.copied = false;
    }),
    onCopy: () => _copy(tab),
  );

  Widget _main(RequestTab? tab) => Column(
    children: [
      RequestTabBar(
        tabs: _tabs,
        active: tab,
        onSelect: (index) => setState(() => _active = index),
        onClose: _close,
        onNewRequest: _newRequest,
      ),
      if (tab == null)
        Expanded(
          child: EmptyPanel(
            title: 'No open requests',
            detail: 'Open a saved request or start a new one',
            action: VexButton(
              label: 'New request',
              glyph: LucideIcons300.plus,
              primary: true,
              onPress: _newRequest,
              child: const Text('New request'),
            ),
          ),
        )
      else
        Expanded(
          child: Column(
            key: ObjectKey(tab),
            children: [
              RequestComposer(
                tab: tab,
                onMethodChanged: (method) {
                  tab.method = method;
                  _edited(tab);
                },
                onEdited: () => _edited(tab),
                onSend: () => _send(tab),
                onCancel: () => _cancel(tab),
                onSave: _session == null ? null : () => _save(tab),
              ),
              Expanded(
                child: RequestWorkArea(
                  request: _requestPanel(tab),
                  response: _responsePanel(tab),
                  requestVisible: _requestVisible,
                  responseVisible: _responseVisible,
                  showResponse: tab.showResponse,
                  split: _split,
                  onPaneSelected: (index) =>
                      setState(() => tab.showResponse = index == 1),
                  onSplitChanged: (split) => setState(() => _split = split),
                ),
              ),
            ],
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final meta = Platform.isMacOS;
    final tab = _tab;
    return CallbackShortcuts(
      bindings: {
        SingleActivator(LogicalKeyboardKey.keyN, meta: meta, control: !meta):
            _newRequest,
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
          if (tab != null) unawaited(_send(tab));
        },
        SingleActivator(
          LogicalKeyboardKey.keyW,
          meta: meta,
          control: !meta,
        ): () {
          if (tab != null) unawaited(_close(tab));
        },
      },
      child: Focus(
        autofocus: true,
        child: ColoredBox(
          color: VexTheme.canvas,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 760;
              return Column(
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _navigation(compact: compact),
                        if (!compact) SizedBox(width: 240, child: _sidebar()),
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _main(tab),
                              if (compact && _narrowSidebarOpen) ...[
                                Positioned.fill(
                                  child: GestureDetector(
                                    onTap: () => setState(
                                      () => _narrowSidebarOpen = false,
                                    ),
                                    child: ColoredBox(
                                      color: VexTheme.shell.withAlpha(0x30),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  bottom: 0,
                                  width: 240,
                                  child: _sidebar(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_writeError != null)
                    StorageNotice(message: _writeError!, retry: _persist),
                  WorkspaceFooter(
                    requestVisible: _requestVisible,
                    responseVisible: _responseVisible,
                    onToggleRequest: tab == null
                        ? null
                        : () => setState(() {
                            _requestVisible = !_requestVisible;
                            if (_requestVisible) tab.showResponse = false;
                          }),
                    onToggleResponse: tab == null
                        ? null
                        : () => setState(() {
                            _responseVisible = !_responseVisible;
                            if (_responseVisible) tab.showResponse = true;
                          }),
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
