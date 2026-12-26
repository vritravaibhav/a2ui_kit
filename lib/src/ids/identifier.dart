/// [id] as an identifier `a2ui_core` accepts: each character an identifier
/// cannot hold becomes `_`, and another first character than a letter or
/// `_` gets a `_` before it.
String identifierFor(String id) {
  var out = id.replaceAll(_notContinue, '_');
  if (out.isEmpty || !_start.hasMatch(out)) out = '_$out';
  return out;
}

final RegExp _notContinue = RegExp(r'[^\p{XID_Continue}]', unicode: true);
final RegExp _start = RegExp(r'^[\p{XID_Start}_]', unicode: true);

// PORT STATUS: confidence=high todos=0 upstream=none
