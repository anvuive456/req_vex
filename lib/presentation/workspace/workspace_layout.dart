import 'package:flutter/foundation.dart';

/// Pane visibility and sizes of the Workspace. Survives tab changes.
class WorkspaceLayout extends ChangeNotifier {
  /// Below this window width the sidebar opens over the work area.
  static const compactWidth = 760.0;

  bool _narrowSidebarOpen = false;
  bool _wideSidebarVisible = true;
  bool _responseVisible = true;
  double _split = 0.5;
  double _sidebarWidth = 240;

  bool sidebarVisible({required bool compact}) =>
      compact ? _narrowSidebarOpen : _wideSidebarVisible;
  bool get responseVisible => _responseVisible;
  double get split => _split;
  double get sidebarWidth => _sidebarWidth;

  void showSidebar({required bool compact}) {
    if (compact) {
      _narrowSidebarOpen = true;
    } else {
      _wideSidebarVisible = true;
    }
    notifyListeners();
  }

  void toggleSidebar({required bool compact}) {
    if (compact) {
      _narrowSidebarOpen = !_narrowSidebarOpen;
    } else {
      _wideSidebarVisible = !_wideSidebarVisible;
    }
    notifyListeners();
  }

  /// Closes the sidebar overlay used in compact windows.
  void dismissSidebar() {
    if (!_narrowSidebarOpen) return;
    _narrowSidebarOpen = false;
    notifyListeners();
  }

  void changeSidebarWidth(double width) {
    if (_sidebarWidth == width) return;
    _sidebarWidth = width;
    notifyListeners();
  }

  void changeSplit(double split) {
    _split = split;
    notifyListeners();
  }

  void toggleResponse() {
    _responseVisible = !_responseVisible;
    notifyListeners();
  }
}
