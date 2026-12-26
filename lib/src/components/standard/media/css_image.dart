import 'package:a2ui_kit/src/components/standard/media/image.dart'
    show naturalSizeOf;
import 'package:a2ui_kit/src/foundation/layout/replaced_box.dart';
import 'package:a2ui_kit/src/foundation/media/network_image.dart';
import 'package:flutter/widgets.dart';

/// An `<img>` CSS sizes by [sizing], for the kit's galleries: the picture
/// decoded no larger than it shows ([kitNetworkImage]) and fit by
/// `object-fit: cover`.
///
/// To a screen reader it is an image named [alt], and nothing when [alt] is
/// empty. A picture that fails to load keeps its box and shows [alt] in it,
/// where a browser draws its broken-image sign and the text.
class CssImage extends StatefulWidget {
  /// The picture at [url].
  const CssImage({
    required this.url,
    required this.alt,
    required this.sizing,
    this.failedStyle,
    super.key,
  });

  /// The picture's URL.
  final String url;

  /// `alt`: what the picture shows.
  final String alt;

  /// The CSS sizes; the picture's own ratio counts only where there is no
  /// `aspect-ratio`.
  final ReplacedSizing sizing;

  /// The style of [alt] where the picture failed to load.
  final TextStyle? failedStyle;

  @override
  State<CssImage> createState() => _CssImageState();
}

class _CssImageState extends State<CssImage> {
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    _loaded,
    onError: _error,
  );
  ImageProvider? _provider;
  Size? _natural;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(CssImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url == widget.url) return;
    _natural = null;
    _failed = false;
    _resolve();
  }

  void _resolve() {
    if (KitImageFailures.hasFailed(widget.url)) {
      _stream?.removeListener(_listener);
      _stream = null;
      _failed = true;
      return;
    }
    final provider = _provider = kitNetworkImage(context, widget.url);
    final stream = provider.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  void _loaded(ImageInfo info, bool synchronousCall) {
    final natural = naturalSizeOf(info);
    if (!mounted || natural == _natural) return;
    setState(() => _natural = natural);
  }

  void _error(Object error, StackTrace? stackTrace) {
    KitImageFailures.markFailed(widget.url);
    if (mounted) setState(() => _failed = true);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alt = widget.alt;
    final provider = _provider;
    final hasName = alt.isNotEmpty;
    return ReplacedBox(
      sizing: widget.sizing,
      naturalSize: _natural,
      child: Semantics(
        image: hasName,
        container: hasName,
        label: hasName ? alt : null,
        child: _failed || provider == null
            ? ExcludeSemantics(
                child: ClipRect(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      alt,
                      style: widget.failedStyle,
                      overflow: TextOverflow.fade,
                    ),
                  ),
                ),
              )
            : Image(
                image: provider,
                fit: BoxFit.cover,
                semanticLabel: hasName ? alt : null,
                excludeFromSemantics: true,
                gaplessPlayback: true,
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
      ),
    );
  }
}

// PORT STATUS: confidence=medium todos=0 upstream=none
