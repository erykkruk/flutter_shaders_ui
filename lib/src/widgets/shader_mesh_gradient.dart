import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/shader_effect_widget.dart';

/// Asset path to the mesh gradient fragment shader bundled with this
/// package.
const String _meshGradientShaderAsset =
    'packages/flutter_shaders_ui/shaders/mesh_gradient.frag';

/// Default palette: indigo, pink, amber, cyan.
const List<Color> _defaultMeshColors = [
  Color(0xFF6366F1),
  Color(0xFFEC4899),
  Color(0xFFF59E0B),
  Color(0xFF06B6D4),
];

/// Number of colour points the shader has uniforms for.
const int _meshPointCount = 4;

/// Default domain warp amount.
const double _defaultMeshWarp = 0.5;

/// Fully opaque alpha channel value.
const double _opaqueAlpha = 1.0;

/// Animated mesh gradient: four soft colour fields drifting into each
/// other, with optional film grain.
///
/// The modern backdrop for onboarding and paywall screens, hero headers,
/// login pages, "AI" surfaces and music players. Put content in [child],
/// or a [FrostedSurface] on top for a glassy card.
///
/// ```dart
/// ShaderMeshGradient(
///   colors: const [
///     Color(0xFF6366F1),
///     Color(0xFFEC4899),
///     Color(0xFFF59E0B),
///     Color(0xFF06B6D4),
///   ],
///   grain: 0.3,
///   child: const Center(child: Text('Welcome')),
/// )
/// ```
///
/// Colour `k` belongs to a point that drifts around a corner: top-left,
/// top-right, bottom-left, bottom-right, in that order. With fewer than
/// four [colors], they repeat in order; extra colours are ignored.
///
/// [speed] `0` gives a static gradient that is rendered once and then
/// costs nothing per frame. When animated, it follows reduced motion and
/// [ShaderPerformance] like every effect in this package. While the
/// shader loads, or if it cannot load, a plain linear gradient of the
/// same colours is shown instead (only when every colour is opaque).
class ShaderMeshGradient extends StatelessWidget {
  /// Creates an animated mesh gradient behind [child].
  ///
  /// [colors] must not be empty.
  const ShaderMeshGradient({
    super.key,
    this.child,
    this.colors = _defaultMeshColors,
    this.speed = 1.0,
    this.warp = _defaultMeshWarp,
    this.grain = 0.0,
    this.enabled = true,
  });

  /// Widget rendered on top of the gradient.
  ///
  /// When null, the gradient fills the space its parent gives it.
  final Widget? child;

  /// Colours of the four drifting points: top-left, top-right, bottom-left,
  /// bottom-right. Must not be empty; repeats when shorter than four, and
  /// colours past the fourth are ignored.
  final List<Color> colors;

  /// Animation speed multiplier. Default 1.0, a slow ambient drift.
  ///
  /// `0` freezes the gradient: it is drawn once and not repainted.
  final double speed;

  /// How much the colour fields fold and bend. Range: 0.0 (plain radial
  /// blend) to 1.0 (strong folds). Default 0.5.
  final double warp;

  /// Amount of static film grain. Range: 0.0 (none, the default) to 1.0.
  ///
  /// A little grain (0.2 to 0.4) hides colour banding on large, smooth
  /// gradients, especially on 8-bit displays.
  final double grain;

  /// Whether the gradient is drawn. When `false`, only [child] renders.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    // Checked here rather than in the constructor: `List.length` cannot be
    // evaluated in a const constructor's assert.
    assert(colors.isNotEmpty, 'colors must not be empty.');
    if (!enabled) {
      return child ?? const SizedBox.shrink();
    }

    final pixel = 1 / (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0);
    final effect = ShaderEffectWidget(
      assetPath: _meshGradientShaderAsset,
      // Speed goes through timeScale so that `0` stops the ticker.
      timeScale: speed,
      uniformSetter: (shader, size, time, i) => _setUniforms(shader, i, pixel),
      // Without a child the effect would collapse to nothing while the
      // shader loads, hiding the fallback gradient below.
      child: child ?? const SizedBox.expand(),
    );

    if (!colors.every((color) => color.a >= _opaqueAlpha)) {
      return effect;
    }

    // The opaque shader covers this completely once it has loaded, so it
    // only shows while loading or after a failed load.
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _pointColors(),
        ),
      ),
      child: effect,
    );
  }

  List<Color> _pointColors() => [
        for (var point = 0; point < _meshPointCount; point++)
          colors[point % colors.length],
      ];

  int _setUniforms(ui.FragmentShader shader, int index, double pixel) {
    var i = index;
    for (final color in _pointColors()) {
      shader.setFloat(i++, color.r);
      shader.setFloat(i++, color.g);
      shader.setFloat(i++, color.b);
      shader.setFloat(i++, color.a);
    }
    shader.setFloat(i++, warp.clamp(0.0, 1.0));
    shader.setFloat(i++, grain.clamp(0.0, 1.0));
    shader.setFloat(i++, pixel);
    return i;
  }
}
