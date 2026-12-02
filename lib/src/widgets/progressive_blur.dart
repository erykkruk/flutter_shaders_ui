import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Default blur sigma at the strong end, in logical pixels.
const double _defaultProgressiveSigma = 20;

/// Default number of blur layers the gradient is built from.
const int _defaultProgressiveSteps = 6;

/// Upper bound on [ProgressiveBlur.steps]. Every step is one backdrop
/// filter, so more than this costs a lot for no visible gain.
const int _maxProgressiveSteps = 12;

/// Opaque white, used only as mask coverage.
const Color _maskOpaque = Color(0xFFFFFFFF);

/// Fully transparent, used only as mask coverage.
const Color _maskClear = Color(0x00FFFFFF);

/// Backdrop blur whose strength fades along a direction: strongest at
/// [begin], gone at [end].
///
/// This is the "variable blur" behind iOS-style navigation bars, tab bars
/// and bottom sheets: content scrolling underneath dissolves into the bar
/// instead of being cut off by a hard frosted edge. Place it above the
/// content, for example in a [Stack] or as an app bar background.
///
/// ```dart
/// Stack(
///   children: [
///     ListView(children: items),
///     const Positioned(
///       top: 0,
///       left: 0,
///       right: 0,
///       height: 120,
///       child: ProgressiveBlur(sigma: 24),
///     ),
///   ],
/// )
/// ```
///
/// The gradient is built from [steps] stacked backdrop blurs, each one
/// faded in by a soft linear ramp, so it needs no special renderer: it
/// works on Skia, Impeller and the web, on every Flutter version this
/// package supports. [child] is painted on top, unblurred.
///
/// Every step reads and blurs the backdrop, so cost grows with [steps] and
/// with the area covered. Keep it to bars and sheet edges rather than
/// whole screens, and avoid many of them on screen at once.
class ProgressiveBlur extends StatelessWidget {
  /// Creates a progressive backdrop blur, strongest at [begin].
  ///
  /// [steps] is clamped to 1 to 12.
  const ProgressiveBlur({
    super.key,
    this.child,
    this.sigma = _defaultProgressiveSigma,
    this.begin = Alignment.topCenter,
    this.end = Alignment.bottomCenter,
    this.steps = _defaultProgressiveSteps,
    this.curve = Curves.easeIn,
    this.tint,
    this.enabled = true,
  })  : assert(sigma >= 0, 'sigma must not be negative.'),
        assert(steps > 0, 'steps must be positive.');

  /// Widget painted on top of the blur, without being blurred itself.
  ///
  /// When null, the blur fills the space its parent gives it.
  final Widget? child;

  /// Blur strength (standard deviation, logical pixels) at [begin].
  ///
  /// `0` disables the blur, leaving only [tint] and [child].
  final double sigma;

  /// Where the blur is strongest. Default: top centre.
  final AlignmentGeometry begin;

  /// Where the blur has faded out completely. Default: bottom centre.
  final AlignmentGeometry end;

  /// Number of stacked blur layers the gradient is built from. Default 6.
  ///
  /// Each layer adds one backdrop filter. Fewer layers are cheaper; more
  /// give a smoother falloff at large [sigma]. Clamped to 1 to 12.
  final int steps;

  /// Shape of the falloff from [end] (curve input `0`) to [begin]
  /// (curve input `1`). Default [Curves.easeIn], which keeps the faded end
  /// sharp for longer, like the iOS scroll edge.
  final Curve curve;

  /// Optional colour laid over the blur, fading from full strength at
  /// [begin] to transparent at [end]. Use a translucent colour, typically
  /// your background at 50 to 80% opacity, to make text on the bar
  /// readable over busy content.
  final Color? tint;

  /// Whether the blur and tint are drawn. When `false`, only [child]
  /// renders.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final content = child;
    if (!enabled) {
      return content ?? const SizedBox.shrink();
    }

    final direction = Directionality.maybeOf(context);
    final from = end.resolve(direction);
    final to = begin.resolve(direction);
    final layers = <Widget>[];

    if (sigma > 0) {
      final count = steps.clamp(1, _maxProgressiveSteps);
      var previous = 0.0;
      for (var step = 1; step <= count; step++) {
        final target = sigma * curve.transform(step / count);
        // Blurring an already blurred backdrop adds variances, so each
        // band contributes only what is missing to reach its target.
        final delta =
            math.sqrt(math.max(target * target - previous * previous, 0));
        previous = target;
        if (delta <= 0) continue;
        layers.add(
          Positioned.fill(
            child: _BlurBand(
              sigma: delta,
              from: from,
              to: to,
              rampStart: (step - 1) / count,
              rampEnd: step / count,
            ),
          ),
        );
      }
    }

    final tintColor = tint;
    if (tintColor != null) {
      layers.add(
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: to,
                  end: from,
                  colors: [tintColor, tintColor.withAlpha(0)],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ClipRect(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          ...layers,
          content ?? const SizedBox.expand(),
        ],
      ),
    );
  }
}

/// One band of the gradient: a backdrop blur whose coverage ramps from
/// zero at [rampStart] to full at [rampEnd] along [from] (`0`) to [to]
/// (`1`), and stays full past it. Bands are stacked, so every later band
/// blurs on top of the earlier ones.
class _BlurBand extends StatelessWidget {
  const _BlurBand({
    required this.sigma,
    required this.from,
    required this.to,
    required this.rampStart,
    required this.rampEnd,
  });

  final double sigma;
  final Alignment from;
  final Alignment to;
  final double rampStart;
  final double rampEnd;

  @override
  Widget build(BuildContext context) {
    // A blur wrapped in a ShaderMask or Opacity reads that layer's empty
    // backdrop on Skia and draws nothing. Instead the mask is painted as
    // the filter's own child: it lands in the layer that already holds the
    // blurred backdrop and cuts its alpha before it is composited back.
    return IgnorePointer(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: CustomPaint(
          painter: _CoveragePainter(
            from: from,
            to: to,
            rampStart: rampStart,
            rampEnd: rampEnd,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Multiplies what is already painted by a linear ramp (`dstIn`).
class _CoveragePainter extends CustomPainter {
  const _CoveragePainter({
    required this.from,
    required this.to,
    required this.rampStart,
    required this.rampEnd,
  });

  final Alignment from;
  final Alignment to;
  final double rampStart;
  final double rampEnd;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ramp = LinearGradient(
      begin: from,
      end: to,
      colors: const [_maskClear, _maskClear, _maskOpaque, _maskOpaque],
      stops: [0, rampStart, rampEnd, 1],
    );
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ramp.createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_CoveragePainter oldDelegate) =>
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.rampStart != rampStart ||
      oldDelegate.rampEnd != rampEnd;
}
