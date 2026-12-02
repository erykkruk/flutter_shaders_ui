import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_shaders_ui/flutter_shaders_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Root-package key of the mesh shader, which loads in tests (the packaged
/// `packages/...` path does not, so the widget itself takes its fallback).
const String _loadableMeshAsset = 'shaders/mesh_gradient.frag';

const double _canvasWidth = 120;
const double _canvasHeight = 200;

/// Stripe width of the test backdrop. Wide enough that a sharp area keeps
/// full contrast and a blurred one visibly loses it.
const double _stripeWidth = 6;

const Color _black = Color(0xFF000000);
const Color _white = Color(0xFFFFFFFF);
const Color _red = Color(0xFFFF0000);
const Color _green = Color(0xFF00FF00);
const Color _blue = Color(0xFF0000FF);

/// Paints vertical black and white stripes.
class _StripesPainter extends CustomPainter {
  const _StripesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _black);
    final white = Paint()..color = _white;
    for (var x = 0.0; x < size.width; x += _stripeWidth * 2) {
      canvas.drawRect(Rect.fromLTWH(x, 0, _stripeWidth, size.height), white);
    }
  }

  @override
  bool shouldRepaint(_StripesPainter oldDelegate) => false;
}

/// Raw RGBA pixels of a rendered boundary.
class _Pixels {
  const _Pixels(this.bytes, this.width);

  final ByteData bytes;
  final int width;

  int red(int x, int y) => bytes.getUint8((y * width + x) * 4);
  int green(int x, int y) => bytes.getUint8((y * width + x) * 4 + 1);
  int blue(int x, int y) => bytes.getUint8((y * width + x) * 4 + 2);

  /// Difference between the brightest and darkest red value across one
  /// stripe period of row [y]. 255 is fully sharp, near 0 fully blurred.
  int contrastAt(int y) {
    final values = [
      for (var x = 40; x < 40 + _stripeWidth * 2; x++) red(x, y),
    ];
    values.sort();
    return values.last - values.first;
  }
}

Future<_Pixels> _render(WidgetTester tester, Widget overlay) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: _canvasWidth,
            height: _canvasHeight,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: CustomPaint(painter: _StripesPainter()),
                ),
                Positioned.fill(child: overlay),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  // Lets a cached shader load resolve and rebuild before capturing.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!;
  });
  return _Pixels(bytes!, _canvasWidth.toInt());
}

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(width: 200, height: 200, child: child),
        ),
      ),
    ),
  );
}

void main() {
  setUp(ShaderCache.clearAll);

  group('ProgressiveBlur', () {
    testWidgets('blurs most at the top and leaves the bottom sharp',
        (tester) async {
      // Arrange & Act
      final pixels = await _render(
        tester,
        const ProgressiveBlur(sigma: 12, curve: Curves.linear),
      );

      // Assert
      final top = pixels.contrastAt(4);
      final middle = pixels.contrastAt(100);
      final bottom = pixels.contrastAt(199);
      expect(bottom, greaterThan(240));
      expect(top, lessThan(middle));
      expect(middle, lessThan(bottom));
      expect(top, lessThan(40));
    });

    testWidgets('fades smoothly, without seams between steps', (tester) async {
      // Arrange & Act
      final pixels = await _render(
        tester,
        const ProgressiveBlur(sigma: 12, steps: 4, curve: Curves.linear),
      );

      // Assert: hard-edged steps would make the sharpness jump at every
      // step boundary; feathered ones change it gradually.
      var largestJump = 0;
      for (var y = 0; y < _canvasHeight - 1; y++) {
        final jump = (pixels.contrastAt(y) - pixels.contrastAt(y + 1)).abs();
        if (jump > largestJump) largestJump = jump;
      }
      expect(largestJump, lessThan(20));
    });

    testWidgets('follows begin and end for the direction', (tester) async {
      // Arrange & Act
      final pixels = await _render(
        tester,
        const ProgressiveBlur(
          sigma: 12,
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
        ),
      );

      // Assert
      expect(pixels.contrastAt(0), greaterThan(240));
      expect(pixels.contrastAt(196), lessThan(40));
    });

    testWidgets('supports diagonal directions', (tester) async {
      // Arrange & Act
      final pixels = await _render(
        tester,
        const ProgressiveBlur(
          sigma: 12,
          begin: Alignment.bottomRight,
          end: Alignment.topLeft,
        ),
      );

      // Assert: the left edge is sharp near the top-left corner and
      // blurred near the bottom-left one, which is closer to `begin`.
      int contrastNear(int x, int y) {
        final values = [
          for (var dx = 0; dx < _stripeWidth * 2; dx++) pixels.red(x + dx, y),
        ];
        values.sort();
        return values.last - values.first;
      }

      expect(contrastNear(0, 2), 255);
      expect(contrastNear(100, 196), lessThan(60));
    });

    testWidgets('builds one backdrop filter per step inside one clip',
        (tester) async {
      // Arrange & Act
      await _pump(tester, const ProgressiveBlur(steps: 4));

      // Assert
      expect(find.byType(BackdropFilter), findsNWidgets(4));
      expect(find.byType(ClipRect), findsOneWidget);
    });

    testWidgets('clamps the number of steps', (tester) async {
      // Arrange & Act
      await _pump(tester, const ProgressiveBlur(steps: 50));

      // Assert
      expect(find.byType(BackdropFilter), findsNWidgets(12));
    });

    testWidgets('draws no blur at zero sigma', (tester) async {
      // Arrange & Act
      await _pump(tester, const ProgressiveBlur(sigma: 0));

      // Assert
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('renders only the child when disabled', (tester) async {
      // Arrange & Act
      await _pump(
        tester,
        const ProgressiveBlur(
          enabled: false,
          tint: _white,
          child: Text('Title'),
        ),
      );

      // Assert
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(DecoratedBox), findsNothing);
      expect(find.text('Title'), findsOneWidget);
    });

    testWidgets('fades the tint from begin to transparent at end',
        (tester) async {
      // Arrange
      const tint = Color(0xCC112233);

      // Act
      await _pump(tester, const ProgressiveBlur(tint: tint));

      // Assert
      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final gradient =
          (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.begin, Alignment.topCenter);
      expect(gradient.end, Alignment.bottomCenter);
      expect(gradient.colors, [tint, tint.withAlpha(0)]);
    });

    testWidgets('keeps the child tappable above the blur', (tester) async {
      // Arrange
      var taps = 0;
      await _pump(
        tester,
        ProgressiveBlur(
          tint: _white,
          child: GestureDetector(
            onTap: () => taps++,
            child: const Text('Back'),
          ),
        ),
      );

      // Act
      await tester.tap(find.text('Back'));

      // Assert
      expect(taps, 1);
    });

    testWidgets('sizes to its child when it has one', (tester) async {
      // Arrange & Act
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: ProgressiveBlur(child: SizedBox(width: 80, height: 30)),
          ),
        ),
      );

      // Assert
      expect(tester.getSize(find.byType(ProgressiveBlur)), const Size(80, 30));
    });

    test('rejects invalid arguments', () {
      expect(() => ProgressiveBlur(sigma: -1), throwsAssertionError);
      expect(() => ProgressiveBlur(steps: 0), throwsAssertionError);
    });
  });

  group('ShaderMeshGradient', () {
    testWidgets('shows a linear gradient of the colours as the fallback',
        (tester) async {
      // Arrange & Act
      await _pump(
        tester,
        const ShaderMeshGradient(colors: [_red, _green, _blue, _white]),
      );
      expect(tester.takeException(), isNotNull);

      // Assert
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(ShaderMeshGradient),
          matching: find.byType(DecoratedBox),
        ),
      );
      final gradient =
          (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors, [_red, _green, _blue, _white]);
      expect(tester.getSize(find.byType(ShaderMeshGradient)).width, 200);
    });

    testWidgets('repeats a short palette and drops extra colours',
        (tester) async {
      // Arrange & Act
      await _pump(tester, const ShaderMeshGradient(colors: [_red, _blue]));
      expect(tester.takeException(), isNotNull);

      // Assert
      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final gradient =
          (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors, [_red, _blue, _red, _blue]);
    });

    testWidgets('skips the fallback when a colour is translucent',
        (tester) async {
      // Arrange & Act
      await _pump(
        tester,
        const ShaderMeshGradient(colors: [_red, Color(0x800000FF)]),
      );
      expect(tester.takeException(), isNotNull);

      // Assert
      expect(find.byType(DecoratedBox), findsNothing);
    });

    testWidgets('passes speed through as the time scale', (tester) async {
      // Arrange & Act
      await _pump(tester, const ShaderMeshGradient(speed: 0));
      expect(tester.takeException(), isNotNull);

      // Assert
      final effect = tester.widget<ShaderEffectWidget>(
        find.byType(ShaderEffectWidget),
      );
      expect(effect.timeScale, 0);
    });

    testWidgets('renders only the child when disabled', (tester) async {
      // Arrange & Act
      await _pump(
        tester,
        const ShaderMeshGradient(enabled: false, child: Text('Hi')),
      );

      // Assert
      expect(find.byType(ShaderEffectWidget), findsNothing);
      expect(find.byType(DecoratedBox), findsNothing);
      expect(find.text('Hi'), findsOneWidget);
    });

    testWidgets('rejects an empty colour list', (tester) async {
      // Arrange & Act
      await _pump(tester, const ShaderMeshGradient(colors: []));

      // Assert
      expect(tester.takeException(), isAssertionError);
    });

    testWidgets('fills every shader uniform and paints each corner colour',
        (tester) async {
      // Arrange: borrow the widget's uniform setter and run it against the
      // real shader, loaded under its root-package key.
      await _pump(
        tester,
        const ShaderMeshGradient(
          colors: [_red, _green, _blue, _white],
          speed: 0,
          warp: 0,
        ),
      );
      expect(tester.takeException(), isNotNull);
      final setter = tester
          .widget<ShaderEffectWidget>(find.byType(ShaderEffectWidget))
          .uniformSetter!;
      final program = await tester.runAsync(
        () => ShaderCache.load(_loadableMeshAsset),
      );
      final probe = program!.fragmentShader();

      // Act
      final next = setter(probe, const Size(100, 100), 0, 3);

      // Assert: the setter writes exactly the shader's uniforms.
      expect(next, 22);
      expect(() => probe.setFloat(next, 0), throwsA(anything));
      probe.dispose();

      // Act: render it.
      final rendered = await _render(
        tester,
        ShaderEffectWidget(
          assetPath: _loadableMeshAsset,
          timeScale: 0,
          uniformSetter: setter,
        ),
      );

      // Assert: points start near their corners, so each corner is
      // dominated by its own colour.
      expect(rendered.red(18, 70), greaterThan(200));
      expect(rendered.green(18, 70), lessThan(120));
      expect(rendered.green(115, 34), greaterThan(200));
      expect(rendered.red(115, 34), lessThan(120));
      expect(rendered.blue(4, 128), greaterThan(200));
      expect(rendered.red(4, 128), lessThan(120));
      expect(rendered.red(102, 186), greaterThan(200));
      expect(rendered.green(102, 186), greaterThan(200));
      expect(rendered.blue(102, 186), greaterThan(200));
    });
  });
}
