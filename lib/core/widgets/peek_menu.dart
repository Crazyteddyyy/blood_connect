import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_colors.dart';

/// One row in the menu under a [PeekMenu] preview.
class PeekAction {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  /// Bold text. Use for the main action.
  final bool isDefault;

  /// Red text. Use for undo-style actions, like "Leave Campaign".
  final bool isDestructive;

  const PeekAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isDefault = false,
    this.isDestructive = false,
  });
}

/// iOS-style long-press preview (a "context menu").
///
/// Long-press [child]: it lifts, the screen blurs, and [preview] opens with
/// [actions] listed under it. A normal tap still goes to [child], so the
/// card works the same as before.
class PeekMenu extends StatefulWidget {
  final Widget child;
  final Widget preview;
  final List<PeekAction> actions;

  /// Corner radius of [child], so the lift shadow matches its shape.
  final double radius;

  /// The preview fills the screen width, up to this size.
  final double previewMaxWidth;

  const PeekMenu({
    super.key,
    required this.child,
    required this.preview,
    required this.actions,
    this.radius = 14,
    this.previewMaxWidth = 420,
  }) : assert(actions.length > 0);

  @override
  State<PeekMenu> createState() => _PeekMenuState();
}

class _PeekMenuState extends State<PeekMenu> {
  /// The card's size at rest. Used to grow it like a picture while pressed,
  /// instead of laying it out again at a bigger size.
  Size? _restSize;

  @override
  Widget build(BuildContext context) {
    return CupertinoContextMenu.builder(
      enableHapticFeedback: true,
      actions: [
        for (final a in widget.actions)
          CupertinoContextMenuAction(
            isDefaultAction: a.isDefault,
            isDestructiveAction: a.isDestructive,
            trailingIcon: a.icon,
            onPressed: () {
              // Close the menu, then act on the page below one frame later.
              // Opening a new screen in the same frame as the close trips a
              // Flutter bug in the screen-reader tree.
              Navigator.of(context, rootNavigator: true).pop();
              WidgetsBinding.instance
                ..addPostFrameCallback((_) {
                  if (mounted) a.onPressed();
                })
                ..scheduleFrame();
            },
            child: Text(a.label, style: const TextStyle(fontFamily: 'Inter')),
          ),
      ],
      builder: (context, animation) {
        // This builder runs in 3 places: the card in the list (this page's
        // route), the floating copy while pressed (no route), and the open
        // menu (its own route). Only the open menu shows the preview.
        final route = ModalRoute.of(context);
        final inMenu = route != null && route != ModalRoute.of(this.context);
        if (inMenu) return _buildPreview(context);

        final t = animation.value / CupertinoContextMenu.animationOpensAt;
        return _buildPressed(t.clamp(0.0, 1.0));
      },
    );
  }

  /// The card at rest (t = 0) and while held down (t up to 1).
  ///
  /// The widget tree is the same for every t. That keeps the card's own tap
  /// alive, so a slow tap still opens it.
  Widget _buildPressed(double t) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rest = _restSize;
        // Only the floating copy gets a tight box (its grown size).
        final grow = t > 0 && rest != null && constraints.isTight;
        final sx = grow ? constraints.maxWidth / rest.width : 1.0;
        final sy = grow ? constraints.maxHeight / rest.height : 1.0;

        return _SizeReporter(
          onSize: (s) {
            if (t == 0) _restSize = s;
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18 * t),
                  blurRadius: 24 * t,
                  offset: Offset(0, 8 * t),
                ),
              ],
            ),
            child: OverflowBox(
              fit: OverflowBoxFit.deferToChild,
              minWidth: grow ? rest.width : null,
              maxWidth: grow ? rest.width : null,
              minHeight: grow ? rest.height : null,
              maxHeight: grow ? rest.height : null,
              child: Transform.scale(
                scaleX: sx,
                scaleY: sy,
                // The floating copy sits above the page, outside any
                // Material, so give the card one.
                child: Material(
                  type: MaterialType.transparency,
                  child: widget.child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The bigger card shown when the menu is open.
  Widget _buildPreview(BuildContext context) {
    final width = math.min(
      MediaQuery.sizeOf(context).width - 40,
      widget.previewMaxWidth,
    );
    final radius = BorderRadius.circular(16);
    return ClipRRect(
      borderRadius: radius,
      child: FittedBox(
        // While it grows, it's scaled and trimmed to fit, never squeezed.
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          child: Material(
            color: AppColors.surface,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: widget.preview,
          ),
        ),
      ),
    );
  }
}

/// Reports its child's size after each layout.
class _SizeReporter extends SingleChildRenderObjectWidget {
  final ValueChanged<Size> onSize;
  const _SizeReporter({required this.onSize, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSizeReporter(onSize);

  @override
  void updateRenderObject(
      BuildContext context, _RenderSizeReporter renderObject) {
    renderObject.onSize = onSize;
  }
}

class _RenderSizeReporter extends RenderProxyBox {
  ValueChanged<Size> onSize;
  _RenderSizeReporter(this.onSize);

  @override
  void performLayout() {
    super.performLayout();
    onSize(size);
  }
}
