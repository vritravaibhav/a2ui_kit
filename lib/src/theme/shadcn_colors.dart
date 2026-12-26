import 'package:a2ui_kit/src/foundation/css/css_color.dart';
import 'package:a2ui_kit/src/foundation/text/sugar_high.dart';
import 'package:a2ui_kit/src/theme/a2ui_kit_theme.dart';
import 'package:a2ui_kit/src/theme/playground_accent.dart';
import 'package:a2ui_kit/src/theme/playground_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The shadcn variables the playground's own controls (a Combobox, a
/// DatePicker, a Switch) are drawn with, in `globals.css:58-116`.
///
/// They follow the theme: while its playground tokens are the playground's,
/// each colour is CopilotKit's; a host's surfaces, ink and accent (as
/// `A2uiKitTheme.fromColorScheme` sets them) take their place.
@immutable
class ShadcnColors {
  const ShadcnColors._({
    required this.background,
    required this.popover,
    required this.muted,
    required this.input,
    required this.ring,
    required this.primary,
    required this.primaryForeground,
    required this.control,
    required this.controlBorder,
  });

  /// The colours of [theme].
  factory ShadcnColors.of(A2uiKitTheme theme) {
    final dark = theme.brightness == Brightness.dark;
    final tokens = theme.playground;
    final own = dark ? _ownDark : _ownLight;
    Color pick(Color mine, Color playgrounds, Color exact) =>
        mine == playgrounds ? exact : mine;
    final (primary, primaryForeground) = playgroundPrimaryOf(theme, dark: dark);
    final input = tokens.ink.withValues(alpha: dark ? .11 : .15);
    return ShadcnColors._(
      background: pick(
        tokens.surface,
        own.surface,
        dark ? oklch(.135, .004, 285) : oklch(.992, .0015, 285),
      ),
      popover: pick(
        tokens.surface,
        own.surface,
        dark ? oklch(.19, .006, 285) : oklch(1, 0, 0),
      ),
      muted: pick(
        tokens.secondary,
        own.secondary,
        dark ? oklch(.23, .006, 285) : oklch(.96, .004, 285),
      ),
      input: input,
      ring: primary.withValues(alpha: primary.a * (dark ? .6 : .5)),
      primary: primary,
      primaryForeground: primaryForeground,
      control: dark ? blackOrWhite(theme.brightness, .025) : _none,
      controlBorder: dark ? blackOrWhite(theme.brightness, .09) : input,
    );
  }

  static const Color _none = Color(0x00000000);
  static final A2uiPlaygroundTokens _ownLight = A2uiPlaygroundTokens.light();
  static final A2uiPlaygroundTokens _ownDark = A2uiPlaygroundTokens.dark();

  /// The page (`--background`): a Switch's thumb.
  final Color background;

  /// A popover's fill (`--popover`).
  final Color popover;

  /// The hover and highlight fill (`--muted`).
  final Color muted;

  /// An input's border, and a Switch that is off (`--input`).
  final Color input;

  /// The border of a focused control (`--ring`); its 3px halo is this at
  /// half strength ([halo]).
  final Color ring;

  /// `ring-ring/50`.
  Color get halo => ring.withValues(alpha: ring.a * .5);

  /// The filled controls (`--primary`), or the host's accent.
  final Color primary;

  /// What is drawn on [primary].
  final Color primaryForeground;

  /// The fill of a control: none in the light, white at 2.5% in the dark
  /// (`control`, inputs.tsx:91-92).
  final Color control;

  /// The border of a control: `--input` in the light, white at 9% in the
  /// dark (`control`, inputs.tsx:91-92).
  final Color controlBorder;
}

/// The playground's `black/[light]` with `dark:white/[dark]` ([light] again
/// when [dark] is null): pure black or white, not the ink token.
Color blackOrWhite(Brightness brightness, double light, [double? dark]) =>
    brightness == Brightness.dark
    ? const Color(0xffffffff).withValues(alpha: dark ?? light)
    : const Color(0xff000000).withValues(alpha: light);

final Map<SugarHighToken, Color> _codeLight = {
  SugarHighToken.classNumber: oklch(.55, .14, 70),
  SugarHighToken.identifier: oklch(.3, .02, 285),
  SugarHighToken.sign: oklch(.5, .02, 285),
  SugarHighToken.property: oklch(.48, .12, 235),
  SugarHighToken.entity: oklch(.5, .13, 160),
  SugarHighToken.jsxLiterals: oklch(.4, .05, 285),
  SugarHighToken.string: oklch(.5, .12, 150),
  SugarHighToken.keyword: oklch(.5, .18, 300),
  SugarHighToken.comment: oklch(.58, .015, 285),
};

final Map<SugarHighToken, Color> _codeDark = {
  SugarHighToken.classNumber: oklch(.82, .12, 75),
  SugarHighToken.identifier: oklch(.9, .02, 285),
  SugarHighToken.sign: oklch(.65, .02, 285),
  SugarHighToken.property: oklch(.78, .1, 225),
  SugarHighToken.entity: oklch(.8, .13, 160),
  SugarHighToken.jsxLiterals: oklch(.85, .05, 285),
  SugarHighToken.string: oklch(.8, .12, 150),
  SugarHighToken.keyword: oklch(.74, .16, 300),
  SugarHighToken.comment: oklch(.55, .02, 285),
};

/// The colour of a [token] of code (`.a2-code`'s `--sh-*`,
/// `globals.css:315-336`); null for spaces and breaks, which have none.
Color? codeTokenColor(SugarHighToken token, Brightness brightness) =>
    (brightness == Brightness.dark ? _codeDark : _codeLight)[token];

// PORT STATUS: confidence=high todos=0 upstream=examples/showcases/a2ui-playground/src/app/globals.css, examples/showcases/a2ui-playground/src/a2ui/catalog/renderers/inputs.tsx
