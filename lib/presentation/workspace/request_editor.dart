import 'package:flutter/widgets.dart';

import 'request_composer.dart';
import 'request_panel.dart';
import 'request_tab.dart';
import 'request_work_area.dart';
import 'response_panel.dart';
import 'workspace_actions.dart';
import 'workspace_view_model.dart';

/// The composer, Request pane and Response pane of one request tab.
class RequestEditor extends StatelessWidget {
  const RequestEditor({
    required this.tab,
    required this.model,
    required this.actions,
    super.key,
  });

  final RequestTab tab;
  final WorkspaceViewModel model;
  final WorkspaceActions actions;

  @override
  Widget build(BuildContext context) {
    final layout = model.layout;
    final (values: variables, :environmentNames) = model.requestVariables(tab);
    return Column(
      children: [
        RequestComposer(
          tab: tab,
          variables: variables,
          onMethodChanged: (method) => model.changeMethod(tab, method),
          onEdited: () => model.edit(tab),
          onCurlError: (message) => actions.showCurlError(context, message),
          onSend: () => model.send(tab),
          onCancel: () => model.cancel(tab),
          onSave: model.snapshot == null
              ? null
              : () => actions.save(context, tab),
        ),
        Expanded(
          child: RequestWorkArea(
            request: RequestPanel(
              tab: tab,
              variables: variables,
              environmentVariables: environmentNames,
              onRemoveField: (fields, field) =>
                  model.removeField(tab, fields, field),
              onSelect: (index) => model.selectRequestSection(tab, index),
              onEdited: () => model.edit(tab),
            ),
            response: ResponsePanel(
              tab: tab,
              onSelect: (index) => model.selectResponseSection(tab, index),
              onFormatSelected: (format) =>
                  model.selectResponseBodyFormat(tab, format),
            ),
            responseVisible: layout.responseVisible,
            showResponse: tab.showResponse,
            split: layout.split,
            onPaneSelected: (index) => model.selectPane(tab, index),
            onSplitChanged: layout.changeSplit,
          ),
        ),
      ],
    );
  }
}
