import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// The text at [url], read as UTF-8; throws when it does not load. A CORS
/// request, as a `<track>`'s is under `crossorigin="anonymous"`.
Future<String> fetchText(Uri url) async {
  final response = await web.window
      .fetch(url.toString().toJS, web.RequestInit(credentials: 'same-origin'))
      .toDart;
  if (!response.ok) throw StateError('HTTP ${response.status}');
  return (await response.text().toDart).toDart;
}

// PORT STATUS: confidence=medium todos=0 upstream=none
