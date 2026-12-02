// package:material_ui needs Flutter 3.47+, so keep material.dart for older SDKs.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_shaders_ui/flutter_shaders_ui.dart';

import 'widgets.dart';

/// Time for one automatic pass from the top of the list to the bottom.
const Duration _autoScrollPass = Duration(seconds: 9);

const Color _background = Color(0xFF0B0F1A);

const List<List<Color>> _tileGradients = [
  [Color(0xFFF472B6), Color(0xFF7C3AED)],
  [Color(0xFF06B6D4), Color(0xFF3B82F6)],
  [Color(0xFFF59E0B), Color(0xFFEF4444)],
  [Color(0xFF10B981), Color(0xFF06B6D4)],
  [Color(0xFF8B5CF6), Color(0xFFEC4899)],
  [Color(0xFFFDE047), Color(0xFF22C55E)],
];

const List<String> _tileTitles = [
  'Neon Nights',
  'Deep Blue',
  'Sunset Drive',
  'Lagoon',
  'Violet Hour',
  'Citrus',
];

class ProgressiveBlurPlayground extends StatefulWidget {
  const ProgressiveBlurPlayground({super.key});

  @override
  State<ProgressiveBlurPlayground> createState() =>
      _ProgressiveBlurPlaygroundState();
}

class _ProgressiveBlurPlaygroundState extends State<ProgressiveBlurPlayground>
    with SingleTickerProviderStateMixin {
  double _sigma = 24;
  double _steps = 6;
  double _tintAlpha = 0.55;
  final _scroll = ScrollController();

  /// Scrolls the list back and forth so the blur has something moving
  /// under it, until the user grabs the list.
  late final AnimationController _autoScroll;

  @override
  void initState() {
    super.initState();
    _autoScroll = AnimationController(vsync: this, duration: _autoScrollPass)
      ..addListener(_followAutoScroll)
      ..repeat(reverse: true);
  }

  void _followAutoScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final eased = Curves.easeInOut.transform(_autoScroll.value);
    _scroll.jumpTo(position.maxScrollExtent * eased);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _autoScroll.stop();
    }
    return false;
  }

  @override
  void dispose() {
    _autoScroll.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tint = _background.withValues(alpha: _tintAlpha);
    final steps = _steps.round();

    return PlaygroundShell(
      title: 'Progressive Blur',
      effect: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: _background),
          NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 170, 16, 120),
              itemCount: 18,
              itemBuilder: (context, index) =>
                  _Tile(key: ValueKey(index), index: index),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 210,
            child: ProgressiveBlur(
              sigma: _sigma,
              steps: steps,
              tint: tint,
              child: const Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 36),
                  child: Text(
                    'Library',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 110,
            child: ProgressiveBlur(
              sigma: _sigma,
              steps: steps,
              tint: tint,
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              child: const Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Icon(Icons.home_rounded, color: Colors.white),
                      Icon(Icons.search_rounded, color: Colors.white60),
                      Icon(Icons.library_music_rounded, color: Colors.white60),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      sliders: [
        ParamSlider(
          label: 'sigma',
          value: _sigma,
          max: 40,
          onChanged: (v) => setState(() => _sigma = v),
        ),
        ParamSlider(
          label: 'steps',
          value: _steps,
          min: 1,
          max: 12,
          onChanged: (v) => setState(() => _steps = v),
        ),
        ParamSlider(
          label: 'tint',
          value: _tintAlpha,
          max: 0.9,
          onChanged: (v) => setState(() => _tintAlpha = v),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.index, super.key});

  final int index;

  @override
  Widget build(BuildContext context) {
    final colors = _tileGradients[index % _tileGradients.length];
    final title = _tileTitles[index % _tileTitles.length];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        height: 96,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.music_note_rounded, color: Colors.white),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Playlist ${index + 1} - 24 songs',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
