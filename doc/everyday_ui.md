# Everyday UI widgets

Widgets for ordinary app screens rather than showpiece effects. Each one
works with a single line, respects reduced motion and `ShaderPerformance`,
and keeps working (without the shader layer) if its shader cannot load.

## ShaderSkeleton

Skeleton loading placeholder. While `isLoading` is `true`, every pixel the
placeholder paints is recoloured to `baseColor`, and a `highlightColor` band
sweeps across. Gaps between shapes stay transparent, so the skeleton follows
your real layout. When loading finishes it cross-fades to `child`.

```dart
ShaderSkeleton(
  isLoading: posts == null,
  placeholder: const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SkeletonBone(width: 160, height: 18),
      SizedBox(height: 8),
      SkeletonBone(),
      SizedBox(height: 8),
      SkeletonBone(width: 220),
    ],
  ),
  child: PostPreview(post: posts!.first),
)
```

| Parameter | Default | Description |
|-----------|---------|-------------|
| `isLoading` | required | Show the skeleton instead of `child` |
| `child` | required | Real content; also the skeleton shape when `placeholder` is null |
| `placeholder` | `null` | Layout used as the skeleton, typically `SkeletonBone`s |
| `baseColor` | theme-aware grey | Bone colour |
| `highlightColor` | theme-aware lighter grey | Sweep colour |
| `speed` | `1.0` | Sweep speed multiplier |
| `bandWidth` | `0.35` | Band width as a fraction of the surface (0.05 to 1.0) |
| `angle` | `0.35` | Sweep angle in radians |
| `fadeDuration` | 250 ms | Cross-fade to content; zero under reduced motion |
| `semanticsLabel` | `'Loading'` | Announced instead of the placeholder |

`SkeletonBone({width, height = 14, borderRadius})` and
`SkeletonBone.circle(size:)` sketch the shapes. Inside a skeleton they take
its bone colour, so the placeholder still looks right without the shader.

Accessibility: while loading, pointer input is ignored and the placeholder is
excluded from semantics, replaced by a live-region `semanticsLabel`.

## FrostedSurface

Frosted glass that really blurs what is behind it (`BackdropFilter` with
`ImageFilter.blur`), with a tint, a hairline border and a fine frost grain
from the glass shader.

```dart
Scaffold(
  extendBodyBehindAppBar: true,
  appBar: PreferredSize(
    preferredSize: const Size.fromHeight(kToolbarHeight),
    child: FrostedSurface(
      borderRadius: BorderRadius.zero,
      child: AppBar(backgroundColor: Colors.transparent, title: const Text('Inbox')),
    ),
  ),
  body: const MessageList(),
)
```

| Parameter | Default | Description |
|-----------|---------|-------------|
| `child` | `null` | Content on the surface |
| `blurSigma` | `16` | Backdrop blur; `0` disables it |
| `tint` | theme-aware translucent white / near-black | Colour over the blur |
| `borderRadius` | 16 | Corner radius; the blur is clipped to it |
| `borderColor` | theme-aware translucent white | Hairline border colour |
| `borderWidth` | `1` | `0` removes the border |
| `frost` | `0.25` | Grain amount; `0` skips the shader |
| `animateFrost` | `false` | Let the grain drift (repaints every frame) |
| `padding` | `null` | Padding around `child` |
| `enabled` | `true` | `false` renders only the padded child |

Performance: the static grain renders once, so the per-frame cost is the
blur itself. Backdrop blur is the expensive part on low-end Android devices,
so avoid stacking many blurred surfaces at once.

## AnimatedGradientBorder

Rounded-rectangle ring with a rotating multi-colour sweep gradient and an
optional soft glow outside it.

```dart
AnimatedGradientBorder(
  enabled: isSelected,
  borderRadius: 18,
  glow: 0.6,
  glowSpread: 10,
  child: PlanCard(plan: plan),
)
```

| Parameter | Default | Description |
|-----------|---------|-------------|
| `child` | required | Widget the border surrounds |
| `colors` | violet, cyan, pink | 1 to 4 colours (extras ignored); the gradient wraps around |
| `borderWidth` | `2` | Ring thickness |
| `borderRadius` | `12` | Outer corner radius; large values give a pill |
| `speed` | `1.0` | One turn every 4 s; `0` keeps it still and stops repainting |
| `glow` | `0.0` | Glow strength (0 to 1), needs `glowSpread` |
| `glowSpread` | `0.0` | Space reserved outside the ring for the glow |
| `enabled` | `true` | `false` hides the ring but keeps the inset |

The child is inset by `borderWidth + glowSpread`. Keep `glowSpread` constant
and animate `glow` or `enabled` so selection changes never move the layout.
For a snug fit, give the child a radius of about `borderRadius - borderWidth`.

## ProgressiveBlur

Backdrop blur that fades along a direction: strongest at `begin`, gone at
`end`. This is the variable blur behind iOS-style navigation bars, tab bars
and sheet edges, where content scrolling underneath dissolves into the bar
instead of meeting a hard frosted edge.

```dart
Stack(
  children: [
    ListView(padding: const EdgeInsets.only(top: 120), children: items),
    Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 120,
      child: ProgressiveBlur(
        sigma: 24,
        tint: Theme.of(context).colorScheme.surface.withValues(alpha: 0.6),
        child: const SafeArea(child: Center(child: Text('Library'))),
      ),
    ),
  ],
)
```

For a bottom bar, flip the direction with
`begin: Alignment.bottomCenter, end: Alignment.topCenter`.

| Parameter | Default | Description |
|-----------|---------|-------------|
| `child` | `null` | Painted on top, unblurred; without it the blur fills its parent |
| `sigma` | `20` | Blur at `begin`; `0` disables the blur |
| `begin` | `Alignment.topCenter` | Where the blur is strongest |
| `end` | `Alignment.bottomCenter` | Where the blur has faded out |
| `steps` | `6` | Stacked blur layers (1 to 12); more is smoother and costlier |
| `curve` | `Curves.easeIn` | Falloff from `end` (0) to `begin` (1) |
| `tint` | `null` | Colour fading from `begin` to transparent at `end` |
| `enabled` | `true` | `false` renders only `child` |

How it works: `steps` plain `BackdropFilter` blurs are stacked, each adding
the variance missing to reach the curve at its position and each faded in
by a soft linear ramp painted into its own layer. There is no special
renderer requirement: it runs on Skia, Impeller and the web, on every
Flutter version the package supports (packages built on
`ImageFilter.shader` need Impeller and Flutter 3.29 or newer).

Performance: every step reads and blurs the backdrop, so cost grows with
`steps` and the area. Keep it to bars and sheet edges, not whole screens.

## ShaderMeshGradient

Animated mesh gradient: four soft colour fields drifting into each other,
with optional film grain. A backdrop for onboarding and paywall screens,
hero headers, login pages and music players.

```dart
ShaderMeshGradient(
  colors: const [
    Color(0xFF6366F1),
    Color(0xFFEC4899),
    Color(0xFFF59E0B),
    Color(0xFF06B6D4),
  ],
  grain: 0.3,
  child: const OnboardingPage(),
)
```

| Parameter | Default | Description |
|-----------|---------|-------------|
| `child` | `null` | Content on top; without it the gradient fills its parent |
| `colors` | indigo, pink, amber, cyan | Point colours: top-left, top-right, bottom-left, bottom-right. Fewer than four repeat; extras are ignored |
| `speed` | `1.0` | Drift speed; `0` renders a still gradient once |
| `warp` | `0.5` | How much the colour fields fold (0 to 1) |
| `grain` | `0.0` | Static film grain (0 to 1); 0.2 to 0.4 hides banding |
| `enabled` | `true` | `false` renders only `child` |

The grain is fixed per physical pixel, so it never flickers. While the
shader loads, or if it fails to load, an ordinary linear gradient of the
same colours is shown (when every colour is opaque). Animation freezes under
reduced motion and follows `ShaderPerformance` frame caps.
