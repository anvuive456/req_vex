import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter/widgets.dart';

import '../controls/choose_menu.dart';
import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';
import 'method_label.dart';
import 'request_tab.dart';
import 'status_dot.dart';
import 'workspace_tab.dart';

class WorkspaceTabBar extends StatefulWidget {
  const WorkspaceTabBar({
    super.key,
    required this.tabs,
    required this.active,
    required this.onSelect,
    required this.onClose,
    required this.onNewRequest,
    required this.onImportCurl,
    required this.onCopyCurl,
  });

  final List<WorkspaceTab> tabs;
  final WorkspaceTab? active;
  final ValueChanged<int> onSelect;
  final ValueChanged<WorkspaceTab> onClose;
  final VoidCallback onNewRequest;
  final VoidCallback onImportCurl;
  final Future<bool> Function()? onCopyCurl;

  @override
  State<WorkspaceTabBar> createState() => _WorkspaceTabBarState();
}

class _WorkspaceTabBarState extends State<WorkspaceTabBar> {
  static const _importLabel = 'Import cURL';
  static const _copyLabel = 'Copy as cURL';
  Timer? _copyFeedback;
  bool _copied = false;

  @override
  void dispose() {
    _copyFeedback?.cancel();
    super.dispose();
  }

  Future<void> _curlMenu(BuildContext context) async {
    final active = widget.active;
    final choice = await chooseMenu(context, [
      _importLabel,
      if (widget.onCopyCurl != null) _copyLabel,
    ], '');
    if (!mounted) return;
    if (choice == _importLabel) {
      widget.onImportCurl();
    } else if (choice == _copyLabel && identical(active, widget.active)) {
      final copied = await widget.onCopyCurl?.call();
      if (!mounted || copied != true || !identical(active, widget.active)) {
        return;
      }
      _copyFeedback?.cancel();
      setState(() => _copied = true);
      _copyFeedback = Timer(const Duration(seconds: 2), () {
        setState(() => _copied = false);
      });
    }
  }

  @override
  void didUpdateWidget(WorkspaceTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    _copyFeedback?.cancel();
    _copied = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final active = widget.active;
      final context = active == null
          ? null
          : GlobalObjectKey(active).currentContext;
      context?.findRenderObject()?.showOnScreen();
    });
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    decoration: const BoxDecoration(
      color: VexTheme.rail,
      border: Border(bottom: BorderSide(color: VexTheme.line)),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        Flexible(
          child: SingleChildScrollView(
            primary: false,
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                for (final (index, tab) in widget.tabs.indexed)
                  _tabButton(index, tab),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        VexButton(
          label: 'New tab',
          glyph: LucideIcons300.plus,
          onPress: widget.onNewRequest,
        ),
        Builder(
          builder: (context) => VexButton(
            label: _copied ? 'cURL copied' : 'cURL',
            glyph: _copied ? LucideIcons300.check : LucideIcons300.terminal,
            onPress: () => _curlMenu(context),
            child: Text(_copied ? 'Copied' : 'cURL'),
          ),
        ),
      ],
    ),
  );

  Widget _tabButton(int index, WorkspaceTab tab) {
    final request = tab is RequestTab ? tab : null;
    final dirty = tab.dirty;
    final selected = widget.active == tab;
    return Center(
      key: GlobalObjectKey(tab),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? VexTheme.paper : null,
          border: Border.all(
            color: selected ? VexTheme.line : const Color(0x00000000),
          ),
          borderRadius: BorderRadius.circular(VexTheme.controlRadius + 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            VexButton(
              label:
                  '${request?.method ?? 'Details'} ${tab.title}${dirty ? ', unsaved changes' : ''}',
              selected: selected,
              fillSelection: false,
              onPress: () => widget.onSelect(index),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (request != null)
                    MethodLabel(request.method)
                  else
                    const Icon(
                      LucideIcons300.folder,
                      size: VexTheme.iconSize,
                      color: VexTheme.subtle,
                    ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 122),
                    child: Text(tab.title, overflow: TextOverflow.ellipsis),
                  ),
                  if (dirty) ...[
                    const SizedBox(width: 8),
                    const StatusDot(VexTheme.warning),
                  ],
                ],
              ),
            ),
            VexButton(
              label: 'Close ${tab.title}',
              glyph: LucideIcons300.x,
              onPress: () => widget.onClose(tab),
            ),
          ],
        ),
      ),
    );
  }
}
