// The dashed border's dashes are Chromium's, as chromium@159.0.8154.13
// spaces them round a path (platform/graphics/styled_stroke_data.cc:40-114,
// `SelectBestDashGap` and `DashEffectFromStrokeStyle`; core/paint/
// box_border_painter.cc:1802-1838, `DrawCurvedDashedDottedBoxSide`).

import 'dart:async';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/components/playground/inputs/playground_controls.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/icons/lucide.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:flutter/widgets.dart';

/// The playground `EmptyState`: nothing to show, said kindly. An inbox icon
/// in a circle, the `title` (14px semibold) and a `description` (12.5px
/// muted, at most 384px wide), centred in a dashed border.
///
/// The button (`actionLabel`) shows only when the model bound `onAction`,
/// and sends it with no arguments. The `icon` prop is ignored, as in the
/// playground (the circle always shows an inbox).
Widget buildEmptyState(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = EmptyStateProps(props);
  final theme = A2uiKitScope.themeOf(context);
  final tokens = theme.playground;
  final description = view.description;
  final actionLabel = view.actionLabel;
  final action = view.onAction;
  return CustomPaint(
    foregroundPainter: _DashedBorder(
      color: blackOrWhite(theme.brightness, .12),
      radius: tokens.radius,
    ),
    child: Padding(
      // `px-6 py-8` inside the 1px border.
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 33),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // `w-full`, where the page leaves the surface its own width.
          const SizedBox(width: double.infinity),
          Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.only(bottom: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: blackOrWhite(theme.brightness, .04),
              border: Border.all(color: tokens.line),
            ),
            // `<Inbox className="size-4.5" />` (feedback.tsx:136).
            child: LucideGlyph(
              lucideImport('Inbox', LucideRelease.playground),
              size: 18,
              color: tokens.mutedForeground,
            ),
          ),
          Text(
            view.title ?? '',
            textAlign: TextAlign.center,
            style: playgroundText(
              14,
              weight: FontWeight.w600,
              color: tokens.foreground,
            ),
          ),
          if (description != null && description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: Text(
                  description,
                  textAlign: TextAlign.center,
                  style: playgroundText(
                    12.5,
                    height: 1.625,
                    color: tokens.mutedForeground,
                  ),
                ),
              ),
            ),
          if (actionLabel != null && actionLabel.isNotEmpty && action != null)
            Padding(
              // `gap-2` and the button's own `mt-2`.
              padding: const EdgeInsets.only(top: 16),
              child: _ActionButton(
                label: actionLabel,
                onPressed: () => unawaited(action()),
              ),
            ),
        ],
      ),
    ),
  );
}

/// shadcn's `Button` with `size="sm"`: 28px tall with 8px corners and
/// 12.8px medium text on the primary fill, 80% of it while hovered.
class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = ShadcnColors.of(A2uiKitScope.themeOf(context));
    final radius = BorderRadius.circular(8);
    final fill = colors.primary;
    return Semantics(
      button: true,
      container: true,
      child: ShadcnPressable(
        onPressed: onPressed,
        borderRadius: radius,
        pressShift: true,
        builder: (context, state) => Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: state.hovered ? fill.withValues(alpha: fill.a * .8) : fill,
            borderRadius: radius,
            border: Border.all(
              color: state.focusVisible ? colors.ring : const Color(0x00000000),
            ),
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: playgroundText(
                12.8,
                weight: FontWeight.w500,
                color: colors.primaryForeground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 1px dashed border with round corners, as Chrome draws one: dashes 3px
/// long along the middle of the border, their gaps the nearest to 2px that
/// goes round evenly.
class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color, required this.radius});

  final Color color;
  final double radius;

  static const double _dash = 3;
  static const double _gap = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ).deflate(.5),
      );
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final metric in centre.computeMetrics()) {
      final length = metric.length.truncateToDouble();
      if (length <= 2 * (_dash + _gap)) {
        canvas.drawPath(centre, paint);
        return;
      }
      final fewer = (length / (_dash + _gap)).floorToDouble();
      final more = fewer + 1;
      final wide = (length - fewer * _dash) / fewer;
      final narrow = (length - more * _dash) / more;
      final gap = narrow <= 0 || (wide - _gap).abs() < (narrow - _gap).abs()
          ? wide
          : narrow;
      final dashes = Path();
      for (var at = 0.0; at < length; at += _dash + gap) {
        dashes.addPath(metric.extractPath(at, at + _dash), Offset.zero);
      }
      canvas.drawPath(dashes, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/feedback.tsx, examples/showcases/a2ui-playground/src/components/ui/button.tsx
