// The one translation of an upstream `<iframe>` (RULEBOOK section 2): the
// element itself on the web, behind a conditional import, and nothing
// elsewhere. Each component decides what it shows off the web.

import 'package:a2ui_kit/src/foundation/media/embed_frame_stub.dart'
    if (dart.library.js_interop) 'package:a2ui_kit/src/foundation/media/embed_frame_web.dart';
import 'package:flutter/widgets.dart';

/// The attributes of an `<iframe>`, each written as HTML writes it; a null
/// one is not set.
@immutable
class EmbedFrameSpec {
  /// A frame of the page at [src], or of the document [srcdoc].
  const EmbedFrameSpec({
    required this.title,
    this.src,
    this.srcdoc,
    this.sandbox,
    this.allow,
    this.referrerPolicy,
    this.allowFullscreen = false,
    this.lazy = false,
    this.ariaLabel,
    this.ariaDescription,
  });

  /// `title`: the frame's name for screen readers.
  final String title;

  /// `src`: the page it shows.
  final String? src;

  /// `srcdoc`: the document it shows.
  final String? srcdoc;

  /// `sandbox`: what the page may do. The empty string allows nothing, null
  /// is no sandbox.
  final String? sandbox;

  /// `allow`: the features the page may use.
  final String? allow;

  /// `referrerpolicy`.
  final String? referrerPolicy;

  /// Whether `allowfullscreen` is set.
  final bool allowFullscreen;

  /// Whether the page loads only near the viewport (`loading="lazy"`).
  final bool lazy;

  /// `aria-label`: the accessibility envelope's name, over [title].
  final String? ariaLabel;

  /// `aria-description`: the accessibility envelope's description.
  final String? ariaDescription;

  /// The attributes set, by name, in the order they are written: `sandbox`
  /// before the page, so the page never loads without it.
  Map<String, String> get attributes => {
    'sandbox': ?sandbox,
    'allow': ?allow,
    if (allowFullscreen) 'allowfullscreen': '',
    'referrerpolicy': ?referrerPolicy,
    if (lazy) 'loading': 'lazy',
    'title': title,
    'aria-label': ?ariaLabel,
    'aria-description': ?ariaDescription,
    'srcdoc': ?srcdoc,
    'src': ?src,
  };

  @override
  bool operator ==(Object other) =>
      other is EmbedFrameSpec &&
      other.title == title &&
      other.src == src &&
      other.srcdoc == srcdoc &&
      other.sandbox == sandbox &&
      other.allow == allow &&
      other.referrerPolicy == referrerPolicy &&
      other.allowFullscreen == allowFullscreen &&
      other.lazy == lazy &&
      other.ariaLabel == ariaLabel &&
      other.ariaDescription == ariaDescription;

  @override
  int get hashCode => Object.hash(
    title,
    src,
    srcdoc,
    sandbox,
    allow,
    referrerPolicy,
    allowFullscreen,
    lazy,
    ariaLabel,
    ariaDescription,
  );
}

/// An `<iframe>` with the attributes of [spec], filling its box. For the web
/// (`kitIsWeb`) only: elsewhere it draws nothing.
class EmbedFrame extends StatelessWidget {
  /// The frame of [spec].
  const EmbedFrame(this.spec, {super.key});

  /// The frame's attributes.
  final EmbedFrameSpec spec;

  @override
  Widget build(BuildContext context) => browserFrame(spec);
}

// PORT STATUS: confidence=medium todos=0 upstream=none
