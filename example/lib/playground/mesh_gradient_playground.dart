// package:material_ui needs Flutter 3.47+, so keep material.dart for older SDKs.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_shaders_ui/flutter_shaders_ui.dart';

import 'widgets.dart';

const List<List<Color>> _palettes = [
  [Color(0xFF6366F1), Color(0xFFEC4899), Color(0xFFF59E0B), Color(0xFF06B6D4)],
  [Color(0xFF0F766E), Color(0xFF22D3EE), Color(0xFF1E3A8A), Color(0xFFA7F3D0)],
  [Color(0xFFFB7185), Color(0xFFFDBA74), Color(0xFF7C3AED), Color(0xFFFDE68A)],
];

const List<String> _paletteNames = ['Candy', 'Lagoon', 'Peach'];

class MeshGradientPlayground extends StatefulWidget {
  const MeshGradientPlayground({super.key});

  @override
  State<MeshGradientPlayground> createState() => _MeshGradientPlaygroundState();
}

class _MeshGradientPlaygroundState extends State<MeshGradientPlayground> {
  double _speed = 1.5;
  double _warp = 0.5;
  double _grain = 0.25;
  int _palette = 0;

  @override
  Widget build(BuildContext context) {
    return PlaygroundShell(
      title: 'Mesh Gradient',
      effect: ShaderMeshGradient(
        colors: _palettes[_palette],
        speed: _speed,
        warp: _warp,
        grain: _grain,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(),
                const Text(
                  'Pay friends\nin a tap',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 40,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Split bills, send money and track it all in one place.',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
                const SizedBox(height: 28),
                FrostedSurface(
                  borderRadius: const BorderRadius.all(Radius.circular(28)),
                  tint: Colors.white.withValues(alpha: 0.22),
                  child: InkWell(
                    borderRadius: const BorderRadius.all(Radius.circular(28)),
                    onTap: () => setState(
                      () => _palette = (_palette + 1) % _palettes.length,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          'Palette: ${_paletteNames[_palette]}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      sliders: [
        ParamSlider(
          label: 'speed',
          value: _speed,
          max: 4,
          onChanged: (v) => setState(() => _speed = v),
        ),
        ParamSlider(
          label: 'warp',
          value: _warp,
          onChanged: (v) => setState(() => _warp = v),
        ),
        ParamSlider(
          label: 'grain',
          value: _grain,
          onChanged: (v) => setState(() => _grain = v),
        ),
      ],
    );
  }
}
