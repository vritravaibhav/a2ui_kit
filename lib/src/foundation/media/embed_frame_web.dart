import 'package:a2ui_kit/src/foundation/media/embed_frame.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// The `<iframe>` of [spec], in the page over the app.
Widget browserFrame(EmbedFrameSpec spec) => _BrowserFrame(spec);

class _BrowserFrame extends StatefulWidget {
  const _BrowserFrame(this.spec);

  final EmbedFrameSpec spec;

  @override
  State<_BrowserFrame> createState() => _BrowserFrameState();
}

class _BrowserFrameState extends State<_BrowserFrame> {
  web.HTMLIFrameElement? _frame;

  /// The attributes the element has now.
  Map<String, String> _set = const {};

  /// Writes what changed only, as React does: writing `src` again would
  /// load the page again.
  void _write() {
    final frame = _frame;
    if (frame == null) return;
    final next = widget.spec.attributes;
    for (final name in _set.keys) {
      if (!next.containsKey(name)) frame.removeAttribute(name);
    }
    for (final MapEntry(key: name, :value) in next.entries) {
      if (_set[name] != value) frame.setAttribute(name, value);
    }
    _set = next;
  }

  void _created(Object element) {
    final frame = element as web.HTMLIFrameElement;
    frame.style
      ..display = 'block'
      ..border = '0'
      ..width = '100%'
      ..height = '100%';
    _frame = frame;
    _set = const {};
    _write();
  }

  @override
  void didUpdateWidget(_BrowserFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spec != widget.spec) _write();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: _created,
  );
}

// PORT STATUS: confidence=medium todos=0 upstream=none
