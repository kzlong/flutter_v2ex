import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Rebase during layout, before painting, rather than jumping a frame later.
/// Applying new dimensions also lets Flutter restart a fling at its new origin.
class AnchoredScrollController extends ScrollController {
  AnchoredScrollController({super.keepScrollOffset = false});
  VoidCallback? _resetOrigin;

  Future<void> scrollToStart({
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.easeOut,
  }) async {
    if (!hasClients) return;
    if (duration == Duration.zero) {
      jumpTo(position.minScrollExtent);
    } else {
      await animateTo(position.minScrollExtent,
          duration: duration, curve: curve);
    }
    if (!hasClients || (position as _AnchoredPosition).isUserDragging) return;
    // The upward sliver's extent is estimated until its oldest cached child is
    // laid out. Re-center on the first item to finish at the exact list start.
    _resetOrigin?.call();
  }

  void rebase(double pixels) {
    if (hasClients) (position as _AnchoredPosition).rebase(pixels);
  }

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics,
      ScrollContext context, ScrollPosition? oldPosition) {
    return _AnchoredPosition(
        physics: physics, context: context, oldPosition: oldPosition,
        keepScrollOffset: keepScrollOffset);
  }
}

class _AnchoredPosition extends ScrollPositionWithSingleContext {
  _AnchoredPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
    required super.keepScrollOffset,
  });

  double? _pendingPixels;
  bool get isUserDragging => activity is DragScrollActivity;

  void rebase(double pixels) {
    _pendingPixels = pixels;
    correctBy(0);
    // A page can insert only off-screen children. Flutter may otherwise reuse
    // the viewport layout and leave the correction pending until the next drag.
    void invalidateViewport(RenderObject object) {
      if (object is RenderViewport) {
        object.markNeedsLayout();
      } else {
        object.visitChildren(invalidateViewport);
      }
    }

    final render = context.notificationContext?.findRenderObject();
    if (render != null) invalidateViewport(render);
  }

  @override
  bool correctForNewDimensions(
      ScrollMetrics oldPosition, ScrollMetrics newPosition) {
    final target = _pendingPixels;
    if (target == null) {
      return super.correctForNewDimensions(oldPosition, newPosition);
    }
    _pendingPixels = null;
    correctPixels(target
        .clamp(newPosition.minScrollExtent, newPosition.maxScrollExtent)
        .toDouble());
    return false;
  }
}

/// A keyed, variable-height list whose visible item survives sorted page merges.
/// The first visible item becomes the center sliver's origin. Items before it
/// grow upwards, so no off-screen item heights have to be guessed or measured.
class AnchoredListView extends StatefulWidget {
  const AnchoredListView({
    super.key,
    required this.itemIds,
    required this.itemBuilder,
    required this.footer,
    required this.controller,
    this.revision = 0,
    this.resetToken = 0,
  });

  final List<String> itemIds;
  final IndexedWidgetBuilder itemBuilder;
  final Widget footer;
  final AnchoredScrollController controller;
  final int revision;
  final int resetToken;

  @override
  State<AnchoredListView> createState() => _AnchoredListViewState();
}

class _AnchoredListViewState extends State<AnchoredListView> {
  final _viewportKey = GlobalKey();
  final _centerKey = GlobalKey();
  final _keys = <String, GlobalKey>{};
  final _idsByKey = <Key, String>{};
  String? _anchorId;

  @override
  void initState() {
    super.initState();
    _anchorId = widget.itemIds.firstOrNull;
    widget.controller._resetOrigin = _resetOrigin;
  }

  void _resetOrigin() {
    if (!mounted) return;
    setState(() => _anchorId = widget.itemIds.firstOrNull);
    widget.controller.rebase(0);
  }

  @override
  void dispose() {
    widget.controller._resetOrigin = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AnchoredListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._resetOrigin = null;
      widget.controller._resetOrigin = _resetOrigin;
    }
    if (oldWidget.resetToken != widget.resetToken) {
      _anchorId = widget.itemIds.firstOrNull;
      widget.controller.rebase(0);
    } else if (oldWidget.revision != widget.revision ||
        !listEquals(oldWidget.itemIds, widget.itemIds)) {
      final viewport = _viewportKey.currentContext?.findRenderObject();
      final surviving = widget.itemIds.toSet();
      String? visible;
      double? visibleTop;
      if (viewport is RenderBox && viewport.hasSize) {
        for (final entry in _keys.entries) {
          if (!surviving.contains(entry.key)) continue;
          final box = entry.value.currentContext?.findRenderObject();
          if (box is! RenderBox || !box.attached || !box.hasSize) continue;
          final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
          if (top + box.size.height <= 0 || top >= viewport.size.height) {
            continue;
          }
          if (visibleTop == null || top < visibleTop) {
            visible = entry.key;
            visibleTop = top;
          }
        }
      }
      _anchorId = visible ?? widget.itemIds.firstOrNull;
      widget.controller.rebase(visibleTop == null ? 0 : -visibleTop);
    }
    final ids = widget.itemIds.toSet();
    _keys.removeWhere((id, key) => !ids.contains(id));
    _idsByKey.removeWhere((key, id) => !ids.contains(id));
  }

  Widget _item(BuildContext context, int index) {
    final id = widget.itemIds[index];
    final key = _keys.putIfAbsent(id, () {
      final key = GlobalKey(debugLabel: 'topic:$id');
      _idsByKey[key] = id;
      return key;
    });
    return KeyedSubtree(key: key, child: widget.itemBuilder(context, index));
  }

  @override
  Widget build(BuildContext context) {
    final indices = <String, int>{
      for (var i = 0; i < widget.itemIds.length; i++) widget.itemIds[i]: i,
    };
    final anchor = indices[_anchorId] ?? 0;
    const footerKey = ValueKey('anchored-list-footer');
    return SizedBox.expand(
      key: _viewportKey,
      child: CustomScrollView(
        controller: widget.controller,
        center: _centerKey,
        physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics()),
        slivers: [
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) => _item(context, anchor - 1 - i),
              childCount: anchor,
              findChildIndexCallback: (key) {
                final i = indices[_idsByKey[key]];
                return i != null && i < anchor ? anchor - 1 - i : null;
              },
            ),
          ),
          SliverList(
            key: _centerKey,
            delegate: SliverChildBuilderDelegate(
              (context, i) => i == widget.itemIds.length - anchor
                  ? KeyedSubtree(key: footerKey, child: widget.footer)
                  : _item(context, anchor + i),
              childCount: widget.itemIds.length - anchor + 1,
              findChildIndexCallback: (key) {
                if (key == footerKey) return widget.itemIds.length - anchor;
                final i = indices[_idsByKey[key]];
                return i != null && i >= anchor ? i - anchor : null;
              },
            ),
          ),
        ],
      ),
    );
  }
}
