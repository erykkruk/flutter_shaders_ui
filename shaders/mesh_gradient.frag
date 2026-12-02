#include <flutter/runtime_effect.glsl>

// --- Standard uniforms ---
uniform vec2 uResolution;   // index 0-1
uniform float uTime;        // index 2

// --- Custom uniforms ---
uniform vec4 uColor0;       // index 3-6   colour of point 0 (RGBA 0-1, straight alpha)
uniform vec4 uColor1;       // index 7-10  colour of point 1
uniform vec4 uColor2;       // index 11-14 colour of point 2
uniform vec4 uColor3;       // index 15-18 colour of point 3
uniform float uWarp;        // index 19    domain warp amount 0-1
uniform float uGrain;       // index 20    film grain amount 0-1
uniform float uPixel;       // index 21    one physical pixel in logical px

out vec4 fragColor;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// Point k drifts on its own slow Lissajous path around a home position,
// so the colours keep shifting without ever lining up into a pattern.
vec2 pointAt(vec2 home, float phase, float t) {
    return home + 0.22 * vec2(
        sin(t * (0.61 + phase * 0.13) + phase * 2.1),
        cos(t * (0.53 + phase * 0.11) + phase * 1.7)
    );
}

// Adds one colour point to the weighted sum. Blending happens in roughly
// linear light (squared), so mixes of saturated colours stay bright
// instead of going muddy.
void accumulate(vec2 p, vec2 point, float aspect, vec4 color,
                inout vec4 sum, inout float total) {
    vec2 d = p - point;
    d.x *= aspect;
    float w = 1.0 / max(dot(d, d), 0.0001);
    w *= w;
    sum += vec4(color.rgb * color.rgb, color.a) * w;
    total += w;
}

void main() {
    vec2 fragCoord = FlutterFragCoord().xy;
    vec2 uv = fragCoord / uResolution;
    float aspect = uResolution.x / max(uResolution.y, 1.0);

    // Time is already scaled by the widget's speed (timeScale).
    float t = uTime * 0.35;

    // Two octaves of sine warp bend the colour fields into soft folds.
    vec2 p = uv;
    p += uWarp * 0.12 * vec2(
        sin(uv.y * 3.1 + t * 1.3),
        cos(uv.x * 2.7 - t * 1.1)
    );
    p += uWarp * 0.06 * vec2(
        sin(uv.y * 6.3 - t * 0.7 + 1.7),
        cos(uv.x * 5.9 + t * 0.9 + 0.5)
    );

    // Inverse-distance weights, squared for broad, soft colour regions.
    vec4 sum = vec4(0.0);
    float total = 0.0;
    accumulate(p, pointAt(vec2(0.15, 0.15), 0.0, t), aspect, uColor0, sum, total);
    accumulate(p, pointAt(vec2(0.85, 0.2), 1.0, t), aspect, uColor1, sum, total);
    accumulate(p, pointAt(vec2(0.2, 0.85), 2.0, t), aspect, uColor2, sum, total);
    accumulate(p, pointAt(vec2(0.85, 0.85), 3.0, t), aspect, uColor3, sum, total);
    vec4 mixed = sum / total;
    vec3 rgb = sqrt(mixed.rgb);
    float alpha = mixed.a;

    // Static per-pixel grain: no time input, so it does not flicker and a
    // frozen gradient stays identical between frames.
    if (uGrain > 0.0) {
        float n = hash(floor(fragCoord / max(uPixel, 0.0001)));
        rgb += (n - 0.5) * uGrain * 0.16;
    }

    rgb = clamp(rgb, 0.0, 1.0);
    fragColor = vec4(rgb * alpha, alpha);
}
