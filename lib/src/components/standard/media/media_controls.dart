// The controls of a media element (`<video controls>`, `<audio controls>`,
// standard/media.tsx:743, :862), which a browser draws itself and Flutter has
// none of: play and pause, the time, a seek bar and the sound, and for a
// video its captions and the full screen. The kit draws them alike on every
// platform, the web included (documented difference, README).

import 'dart:async';
import 'dart:math' as math;

import 'package:a2ui_kit/src/components/standard/inputs/controls.dart';
import 'package:a2ui_kit/src/foundation/icons/lucide.dart';
import 'package:a2ui_kit/src/foundation/interaction/focus_visible.dart';
import 'package:a2ui_kit/src/foundation/media/kit_media.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The height of [KitMediaControls], as Chrome's audio player's.
const double mediaControlsHeight = 54;

/// The control bar of [media], filling its width. In a narrow box the time
/// goes first, then the captions button, the sound and the seek bar; play
/// always stays.
class KitMediaControls extends StatelessWidget {
  /// Controls [media], drawn in [color].
  const KitMediaControls({
    required this.media,
    required this.color,
    this.onFullScreen,
    this.isFullScreen = false,
    super.key,
  });

  /// The media.
  final KitMedia media;

  /// The colour of the icons, the time and the seek bar.
  final Color color;

  /// Opens or leaves the full screen; null for no such button.
  final VoidCallback? onFullScreen;

  /// Whether the full screen shows.
  final bool isFullScreen;

  static const double _button = 36;
  static const double _minSeek = 48;

  @override
  Widget build(BuildContext context) => Directionality(
    // Chrome's media controls run left to right in every language.
    textDirection: TextDirection.ltr,
    child: ListenableBuilder(
      listenable: media,
      builder: (context, _) => LayoutBuilder(builder: _bar),
    ),
  );

  Widget _bar(BuildContext context, BoxConstraints constraints) {
    final value = media.value;
    final isReady = media.state == KitMediaState.ready;
    final time = '${mediaTime(value.position)} / ${mediaTime(value.duration)}';
    final style = TextStyle(
      color: color,
      fontSize: 12,
      height: 1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final hasCaptions = media.captions.any((track) => track.isDrawn);
    // What is left after the bar's padding, play and a gap.
    var room = constraints.maxWidth - 16 - _button;
    bool takes(double width, {bool wanted = true}) {
      if (!wanted || room < width) return false;
      room -= width;
      return true;
    }

    final showsFullScreen = takes(_button, wanted: onFullScreen != null);
    final showsSeek = takes(_minSeek + 16);
    final showsMute = takes(_button);
    final showsCaptions = takes(_button, wanted: hasCaptions);
    final showsTime = takes(_widthOf(context, time, style) + 8);
    final track = media.track;
    return SizedBox(
      height: mediaControlsHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            _ControlButton(
              icon: value.isPlaying ? 'pause' : 'play',
              label: value.isPlaying ? 'Pause' : 'Play',
              color: color,
              onTap: isReady ? () => unawaited(media.toggle()) : null,
            ),
            if (showsTime)
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 4),
                child: Text(time, style: style, maxLines: 1),
              ),
            Expanded(
              child: showsSeek
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: _SeekBar(media: media, color: color),
                    )
                  : const SizedBox.shrink(),
            ),
            if (showsMute)
              _ControlButton(
                icon: value.volume > 0 ? 'volume-2' : 'volume-x',
                label: value.volume > 0 ? 'Mute' : 'Unmute',
                color: color,
                onTap: isReady ? () => unawaited(media.toggleMuted()) : null,
              ),
            if (showsCaptions)
              _ControlButton(
                icon: track == null ? 'captions-off' : 'captions',
                label: 'Captions',
                value: track == null ? 'Off' : media.captions[track].name,
                color: color,
                onTap: isReady ? () => unawaited(media.nextTrack()) : null,
              ),
            if (showsFullScreen)
              _ControlButton(
                icon: isFullScreen ? 'minimize' : 'maximize',
                label: isFullScreen ? 'Exit full screen' : 'Full screen',
                color: color,
                onTap: onFullScreen,
              ),
          ],
        ),
      ),
    );
  }

  static double _widthOf(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
  }
}

/// An icon button of the bar; greyed and out of the tab order without
/// [onTap].
class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.value,
  });

  final String icon;
  final String label;
  final String? value;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    final data = lucideIcon(icon, release: LucideRelease.reactCore);
    final face = SizedBox.square(
      dimension: KitMediaControls._button,
      child: Center(
        child: data == null
            ? null
            : LucideGlyph(
                data,
                color: onTap == null ? color.withValues(alpha: .4) : color,
              ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      value: value,
      onTap: onTap,
      child: onTap == null
          ? ExcludeSemantics(child: face)
          : Activatable(
              excludeSemantics: true,
              onActivate: onTap,
              borderRadius: BorderRadius.circular(8),
              ringOffset: -2,
              child: face,
            ),
    );
  }
}

/// The seek bar: a tap or a drag moves the media, and so do the arrow keys
/// (five seconds), Home and End, as in a browser.
class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.media, required this.color});

  final KitMedia media;
  final Color color;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  static const Duration _step = Duration(seconds: 5);

  late final FocusNode _node = FocusNode(debugLabel: 'a2ui media seek bar');
  late final FocusVisibility _focus = FocusVisibility(_node)
    ..addListener(_changed);

  /// Where a drag is, 0 to 1; null with none.
  double? _drag;

  void _changed() => setState(() {});

  @override
  void dispose() {
    _focus
      ..removeListener(_changed)
      ..dispose();
    _node.dispose();
    super.dispose();
  }

  Duration get _duration => widget.media.value.duration;

  bool get _canSeek =>
      widget.media.state == KitMediaState.ready && _duration > Duration.zero;

  void _by(Duration delta) =>
      unawaited(widget.media.seek(widget.media.value.position + delta));

  void _seekTo(double fraction) =>
      unawaited(widget.media.seek(_duration * fraction));

  double _fractionAt(double dx) {
    final width = (context.findRenderObject()! as RenderBox).size.width;
    return width <= 0 ? 0 : (dx / width).clamp(0, 1).toDouble();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !_canSeek) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown:
        _by(-_step);
      case LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp:
        _by(_step);
      case LogicalKeyboardKey.home:
        _seekTo(0);
      case LogicalKeyboardKey.end:
        _seekTo(1);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.media.value;
    final total = _duration.inMilliseconds;
    double part(Duration time) =>
        total <= 0 ? 0 : (time.inMilliseconds / total).clamp(0, 1).toDouble();
    final played = _drag ?? part(value.position);
    final buffered = value.buffered.isEmpty
        ? 0.0
        : part(value.buffered.last.end);
    final canSeek = _canSeek;
    String at(Duration time) => mediaTime(
      time < Duration.zero
          ? Duration.zero
          : time > _duration
          ? _duration
          : time,
    );
    return Semantics(
      container: true,
      slider: true,
      enabled: canSeek,
      label: 'Seek',
      value: at(value.position),
      increasedValue: canSeek ? at(value.position + _step) : null,
      decreasedValue: canSeek ? at(value.position - _step) : null,
      onIncrease: canSeek ? () => _by(_step) : null,
      onDecrease: canSeek ? () => _by(-_step) : null,
      child: Focus(
        focusNode: _node,
        canRequestFocus: canSeek,
        onKeyEvent: _key,
        child: _focus.listen(
          child: MouseRegion(
            cursor: canSeek
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: canSeek
                  ? (details) => _seekTo(_fractionAt(details.localPosition.dx))
                  : null,
              onHorizontalDragStart: canSeek
                  ? (details) => setState(
                      () => _drag = _fractionAt(details.localPosition.dx),
                    )
                  : null,
              onHorizontalDragUpdate: canSeek
                  ? (details) => setState(
                      () => _drag = _fractionAt(details.localPosition.dx),
                    )
                  : null,
              onHorizontalDragEnd: canSeek
                  ? (_) {
                      final drag = _drag;
                      setState(() => _drag = null);
                      if (drag != null) _seekTo(drag);
                    }
                  : null,
              onHorizontalDragCancel: canSeek
                  ? () => setState(() => _drag = null)
                  : null,
              child: FocusRing(
                visible: _focus.visible,
                borderRadius: BorderRadius.circular(6),
                child: CustomPaint(
                  painter: _SeekPainter(
                    color: widget.color,
                    played: played,
                    buffered: buffered,
                    enabled: canSeek,
                  ),
                  child: const SizedBox(height: 24, width: double.infinity),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeekPainter extends CustomPainter {
  const _SeekPainter({
    required this.color,
    required this.played,
    required this.buffered,
    required this.enabled,
  });

  final Color color;
  final double played;
  final double buffered;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    void line(double part, double alpha) => canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        size.height / 2 - 2,
        size.width * part,
        size.height / 2 + 2,
        const Radius.circular(2),
      ),
      Paint()..color = color.withValues(alpha: color.a * alpha),
    );
    line(1, .2);
    line(math.max(buffered, played), .25);
    line(played, 1);
    if (!enabled) return;
    canvas.drawCircle(
      Offset(size.width * played, size.height / 2),
      6,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_SeekPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.played != played ||
      oldDelegate.buffered != buffered ||
      oldDelegate.enabled != enabled;
}

// PORT STATUS: confidence=medium todos=0 upstream=none
