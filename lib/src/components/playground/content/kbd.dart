import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_kit/src/components/playground/common.dart';
import 'package:a2ui_kit/src/document/props.g.dart';
import 'package:a2ui_kit/src/foundation/css/css_length.dart';
import 'package:a2ui_kit/src/foundation/layout/box_style.dart';
import 'package:a2ui_kit/src/foundation/layout/render_css_flex.dart';
import 'package:a2ui_kit/src/foundation/node_watch.dart';
import 'package:a2ui_kit/src/foundation/scope.dart';
import 'package:a2ui_kit/src/theme/shadcn_colors.dart';
import 'package:flutter/widgets.dart';

/// The playground `Kbd`: a keyboard shortcut, each of its `keys` on a key
/// cap, with an optional `label` after them.
///
/// A cap is at least 24px wide with 8px corners, a 15% border (2px at the
/// bottom) and a 6% fill, black or white by the theme's brightness, its key
/// in 11px medium mono; the caps are 4px apart and the 12.5px muted label
/// 8px after them.
Widget buildKbd(
  BuildContext context,
  KitNode node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final view = KbdProps(props);
  final theme = A2uiKitScope.themeOf(context);
  final tokens = theme.playground;
  final type = theme.typography;
  final label = view.label;
  final edge = blackOrWhite(theme.brightness, .15);
  final cap = BoxDecoration(
    color: blackOrWhite(theme.brightness, .06),
    borderRadius: BorderRadius.circular(8),
    // `border border-b-2`.
    border: Border(
      top: BorderSide(color: edge),
      left: BorderSide(color: edge),
      right: BorderSide(color: edge),
      bottom: BorderSide(color: edge, width: 2),
    ),
  );
  final keyStyle =
      playgroundText(
        11,
        weight: FontWeight.w500,
        color: tokens.foreground.withValues(alpha: tokens.foreground.a * .9),
      ).copyWith(
        fontFamily: type.monoFontFamily,
        fontFamilyFallback: type.monoFontFamilyFallback,
      );
  return CssFlex(
    flex: const A2uiFlexStyle(
      direction: Axis.horizontal,
      align: A2uiAlign.center,
      columnGap: 8,
    ),
    box: const A2uiBoxStyle(fill: false),
    children: [
      CssFlexItem(
        style: A2uiFlexItemStyle.normal,
        child: CssFlex(
          flex: const A2uiFlexStyle(
            direction: Axis.horizontal,
            align: A2uiAlign.center,
            columnGap: 4,
          ),
          box: const A2uiBoxStyle(fill: false),
          children: [
            for (final key in view.keys)
              CssFlexItem(
                style: const A2uiFlexItemStyle(minWidth: A2uiLength.px(24)),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: cap,
                  child: Text(
                    playgroundString(ComponentProps.unwrap(key)),
                    textAlign: TextAlign.center,
                    style: keyStyle,
                  ),
                ),
              ),
          ],
        ),
      ),
      if (label != null && label.isNotEmpty)
        CssFlexItem(
          style: A2uiFlexItemStyle.normal,
          child: Text(
            label,
            style: playgroundText(12.5, color: tokens.mutedForeground),
          ),
        ),
    ],
  );
}

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/content.tsx
