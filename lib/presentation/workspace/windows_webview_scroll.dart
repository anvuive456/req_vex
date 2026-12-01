import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Routes WebView2 scrolling using Flutter's signed content offsets.
class WindowsWebViewScroll extends SingleChildRenderObjectWidget {
  const WindowsWebViewScroll({
    super.key,
    required this.onScroll,
    required super.child,
  });

  final void Function(Offset position, Offset delta) onScroll;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWebViewScroll(onScroll);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderWebViewScroll).onScroll = onScroll;
  }
}

class _RenderWebViewScroll extends RenderProxyBox {
  _RenderWebViewScroll(this.onScroll);

  void Function(Offset position, Offset delta) onScroll;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      super.hitTestChildren(_WebViewHitTestResult(result), position: position);

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerScrollEvent) {
      GestureBinding.instance.pointerSignalResolver.register(
        event,
        (_) => onScroll(event.localPosition, event.scrollDelta),
      );
    } else if (event is PointerPanZoomUpdateEvent) {
      final delta = -event.localPanDelta;
      if (delta != Offset.zero) onScroll(event.localPosition, delta);
    }
  }
}

class _WebViewHitTestResult extends BoxHitTestResult {
  _WebViewHitTestResult(super.result) : super.wrap();

  @override
  void add(HitTestEntry entry) {
    // The Windows texture's Listener also synthesizes a wheel event. Preserve
    // its other input handlers while keeping one route for scrolling.
    final target = entry.target;
    if (entry is BoxHitTestEntry &&
        target is RenderPointerListener &&
        (target.onPointerSignal != null ||
            target.onPointerPanZoomUpdate != null)) {
      super.add(HitTestEntry(_NonScrollTarget(entry)));
    } else {
      super.add(entry);
    }
  }
}

class _NonScrollTarget implements HitTestTarget {
  _NonScrollTarget(this.original);

  final BoxHitTestEntry original;

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerScrollEvent || event is PointerPanZoomUpdateEvent) {
      return;
    }
    original.target.handleEvent(event, original);
  }
}
