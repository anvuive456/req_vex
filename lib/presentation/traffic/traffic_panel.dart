import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../controls/vex_button.dart';
import '../theme/vex_theme.dart';
import '../workspace/status_dot.dart';
import 'traffic_details.dart';
import 'traffic_filter_bar.dart';
import 'traffic_table.dart';
import 'traffic_view_model.dart';

/// The Traffic screen: capture controls, filters, the request table and the
/// selected request's details.
class TrafficPanel extends StatelessWidget {
  const TrafficPanel({required this.model, super.key});

  static const maxDetailsWidth = 360.0;

  final TrafficViewModel model;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final requests = model.visibleRequests;
      final details = model.selected;
      return ColoredBox(
        color: VexTheme.canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CaptureBar(model: model),
            TrafficFilterBar(model: model),
            Expanded(
              child: LayoutBuilder(
                builder: (context, bounds) => Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ColoredBox(
                        color: VexTheme.paper,
                        child: TrafficTable(
                          requests: requests,
                          selectedId: model.selectedId,
                          iconFor: model.iconFor,
                          onSelect: model.select,
                        ),
                      ),
                    ),
                    if (details != null)
                      SizedBox(
                        width: math.min(
                          maxDetailsWidth,
                          bounds.maxWidth * 0.45,
                        ),
                        child: TrafficDetails(
                          request: details,
                          icon: model.iconFor(details.app),
                          onClose: () => model.select(null),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Container(
              constraints: const BoxConstraints(minHeight: 32),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              alignment: Alignment.centerLeft,
              decoration: const BoxDecoration(
                color: VexTheme.canvas,
                border: Border(top: BorderSide(color: VexTheme.line)),
              ),
              child: Text(
                '${requests.length} of ${model.totalCount} requests',
                style: VexTheme.text(size: 12, color: VexTheme.subtle),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _CaptureBar extends StatelessWidget {
  const _CaptureBar({required this.model});

  final TrafficViewModel model;

  @override
  Widget build(BuildContext context) {
    final statusColor = model.failed
        ? VexTheme.error
        : model.busy
        ? VexTheme.accent
        : model.capturing
        ? VexTheme.success
        : VexTheme.subtle;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: VexTheme.rail,
        border: Border(bottom: BorderSide(color: VexTheme.line)),
      ),
      child: Row(
        spacing: 8,
        children: [
          VexButton(
            label: model.capturing ? 'Stop capture' : 'Start capture',
            glyph: model.capturing
                ? LucideIcons300.square
                : LucideIcons300.play,
            primary: !model.capturing,
            outline: model.capturing,
            onPress: model.capturing
                ? model.stop
                : model.busy
                ? null
                : model.start,
            child: Text(model.capturing ? 'Stop capture' : 'Start capture'),
          ),
          if (model.certificatePath != null)
            VexButton(
              label: 'Open HTTPS certificate',
              glyph: LucideIcons300.shieldCheck,
              outline: true,
              onPress: model.openCertificate,
              child: const Text('HTTPS certificate'),
            ),
          StatusDot(statusColor),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                model.status,
                overflow: TextOverflow.ellipsis,
                style: VexTheme.text(size: 12, color: VexTheme.subtle),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
