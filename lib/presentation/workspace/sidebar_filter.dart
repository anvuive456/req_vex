import 'package:flutter/widgets.dart';

import '../../domain/history_entry.dart';
import '../../domain/request_collection.dart';
import '../../domain/saved_request.dart';

/// The sidebar's filter text and expanded collection rows.
class SidebarFilter {
  final search = TextEditingController();
  final _expanded = <String>{};

  String get _query => search.text.trim().toLowerCase();
  bool get isFiltering => _query.isNotEmpty;

  List<HistoryEntry> history(Iterable<HistoryEntry> entries) {
    final query = _query;
    return entries
        .where(
          (entry) => '${entry.request.method} ${entry.request.url}'
              .toLowerCase()
              .contains(query),
        )
        .toList();
  }

  List<RequestCollection> collections(Iterable<RequestCollection> roots) =>
      roots.where(matchesCollection).toList();

  bool matchesCollectionName(RequestCollection collection) =>
      collection.name.toLowerCase().contains(_query);

  bool matchesCollection(RequestCollection collection) =>
      matchesCollectionName(collection) ||
      matchingRequests(collection).isNotEmpty ||
      collection.folders.any(matchesCollection);

  Iterable<SavedRequest> matchingRequests(
    RequestCollection collection, {
    bool includeAll = false,
  }) {
    final query = _query;
    if (includeAll || matchesCollectionName(collection)) {
      return collection.requests;
    }
    return collection.requests.where(
      (item) =>
          item.name.toLowerCase().contains(query) ||
          item.request.url.toLowerCase().contains(query),
    );
  }

  bool isExpanded(String id) => isFiltering || _expanded.contains(id);

  void toggle(String id) {
    if (!_expanded.remove(id)) _expanded.add(id);
  }

  void expandAll(Iterable<String> ids) => _expanded.addAll(ids);

  void collapse(String id) => _expanded.remove(id);

  void dispose() => search.dispose();
}
