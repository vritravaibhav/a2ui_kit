// The open dialogs, newest last, as react-core's overlay-stack.ts keeps
// them: one listener closes the newest on Escape, so an overlay inside a
// Modal closes alone, and the Modal only on the next Escape.
//
// CopilotKit's Lightbox is on this stack too. Here it is a route of the root
// Navigator, whose own Escape closes it before a dialog under it hears the
// key, and whose dialogs are not of the current route meanwhile: the newest
// overlay closes first either way.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// One open overlay of the stack Escape closes from the top.
class OpenOverlay {
  /// An overlay that [close] closes; [isCurrent] says whether its route is
  /// the one the user sees.
  OpenOverlay({required this.close, required this.isCurrent});

  /// Closes the overlay.
  final VoidCallback close;

  /// Whether the overlay's route is the current one: a page or a Lightbox
  /// over it takes the keys.
  final ValueGetter<bool> isCurrent;

  static final List<OpenOverlay> _open = [];
  static FocusManager? _manager;
  static bool _backHandled = false;

  /// The newest open overlay of the current route.
  static OpenOverlay? get _newest {
    for (final overlay in _open.reversed) {
      if (overlay.isCurrent()) return overlay;
    }
    return null;
  }

  /// Puts the overlay on the stack as the newest, as it opens.
  void add() {
    if (_open.isEmpty) {
      // A key no focused widget took: what `document` hears after every
      // element's own handler (overlay-stack.ts:31).
      _manager = FocusManager.instance..addLateKeyEventHandler(handleKey);
    }
    _open.add(this);
  }

  /// Takes the overlay off the stack, as it closes.
  void remove() {
    _open.remove(this);
    if (_open.isEmpty) {
      _manager?.removeLateKeyEventHandler(handleKey);
      _manager = null;
    }
  }

  /// Closes the newest overlay when [event] is Escape going down.
  static KeyEventResult handleKey(KeyEvent event) {
    if (event is KeyUpEvent || event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    final newest = _newest;
    if (newest == null) return KeyEventResult.ignored;
    newest.close();
    return KeyEventResult.handled;
  }

  /// Closes the newest overlay for a system back gesture. Every open
  /// dialog's `PopScope` hears a pop it blocked, all in one event: only the
  /// first call of an event closes one.
  static void handleBack() {
    if (_backHandled) return;
    _backHandled = true;
    scheduleMicrotask(() => _backHandled = false);
    _newest?.close();
  }
}

// PORT STATUS: confidence=high todos=0 upstream=packages/react-core/src/v2/generative-ui/standard/overlay-stack.ts
