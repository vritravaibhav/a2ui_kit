import 'dart:convert';

import 'package:flutter/services.dart';

/// The text at [url], read as UTF-8; throws when it does not load. A `data:`
/// URL holds its own text.
Future<String> fetchText(Uri url) async {
  final data = url.data;
  return data == null
      ? await NetworkAssetBundle(url).loadString('', cache: false)
      : utf8.decode(data.contentAsBytes());
}

// PORT STATUS: confidence=medium todos=0 upstream=none
