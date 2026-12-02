import 'package:flutter/widgets.dart';

import '../../application/collection_import/collection_import.dart';
import '../../domain/request_collection.dart';
import '../../domain/saved_request.dart';
import '../dialogs/import_collection_dialog.dart';
import '../dialogs/vex_dialogs.dart';
import 'request_tab.dart';
import 'workspace_tab.dart';
import 'workspace_view_model.dart';

/// Workspace commands that ask the user before changing the model.
class WorkspaceActions {
  const WorkspaceActions(this.model);

  final WorkspaceViewModel model;

  Future<void> close(BuildContext context, WorkspaceTab tab) async {
    if (tab is RequestTab && tab.dirty) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Discard unsaved changes?',
        description: 'Changes to ${tab.title} will be discarded.',
        action: 'Discard',
      );
      if (!confirmed) return;
    }
    if (context.mounted) model.closeTab(tab);
  }

  Future<void> save(BuildContext context, RequestTab tab) async {
    final snapshot = model.snapshot;
    if (snapshot == null || await model.updateSaved(tab)) return;
    if (!context.mounted || !model.tabs.contains(tab)) return;
    final choice = await showNameDialog(
      context,
      title: 'Save request',
      label: 'Request name',
      action: 'Save',
      initial: tab.title == 'Untitled' ? '' : tab.title,
      destinations: snapshot.collections,
    );
    if (context.mounted && choice != null) {
      await model.saveNew(
        tab,
        name: choice.name,
        collectionId: choice.destination?.id,
        newCollection: choice.newCollection,
      );
    }
  }

  Future<void> newCollection(BuildContext context) async {
    final choice = await showNameDialog(
      context,
      title: 'New collection',
      label: 'Collection name',
      action: 'Create',
    );
    if (context.mounted && choice != null) {
      await model.createCollection(choice.name);
    }
  }

  Future<void> newFolder(BuildContext context, RequestCollection parent) async {
    final choice = await showNameDialog(
      context,
      title: 'New folder',
      label: 'Folder name',
      action: 'Create',
    );
    if (context.mounted && choice != null) {
      await model.createFolder(parent.id, choice.name);
    }
  }

  Future<void> importCollection(BuildContext context) async {
    final collection = await showVexDialog<ImportedCollection>(
      context,
      builder: (_) => ImportCollectionDialog(load: model.loadCollection),
    );
    if (context.mounted && collection != null) {
      await model.importCollection(collection);
    }
  }

  Future<void> deleteCollection(
    BuildContext context,
    RequestCollection collection, {
    required bool isFolder,
  }) async {
    final requestCount = collection.tree.fold(
      0,
      (total, item) => total + item.requests.length,
    );
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${isFolder ? 'folder' : 'collection'}?',
      description:
          '${collection.name} and its contents will be removed, including $requestCount saved requests.',
      action: 'Delete',
    );
    if (context.mounted && confirmed) {
      await model.deleteCollection(collection.id);
    }
  }

  Future<void> deleteSaved(
    BuildContext context,
    RequestCollection collection,
    SavedRequest request,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete saved request?',
      description: '${request.name} will be removed from ${collection.name}.',
      action: 'Delete',
    );
    if (context.mounted && confirmed) {
      await model.deleteSaved(collection.id, request.id);
    }
  }

  Future<void> clearHistory(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Clear request history?',
      description: 'Recent requests will be removed from this device.',
      action: 'Clear',
    );
    if (context.mounted && confirmed) await model.clearHistory();
  }

  Future<void> showCurlError(BuildContext context, String message) =>
      showMessageDialog(
        context,
        title: 'Invalid cURL command',
        message: message,
      );
}
