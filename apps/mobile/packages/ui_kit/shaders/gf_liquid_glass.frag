#version 460 core

// YourTJ Hub Liquid Glass optical bevel refraction & Fresnel specular rim shader.
// Compatible with Flutter Impeller (Metal / Vulkan / OpenGL ES).
//
// Design invariants:
// 1. Interior reading zone (d <= -u_bevel) has ZERO UV displacement and ZERO
//    chromatic dispersion so icons and Chinese text stay razor sharp.
// 2. Bevel-only Snell refraction & subtle edge dispersion concentrate strictly
//    within the outer bevel band to stay < 2.0ms on 120Hz ProMotion.
// 3. OpenGL ES Y-axis inversion is guarded via IMPELLER_TARGET_OPENGLES.

#include <flutter/runtime_effect.glsl>

// Automatically populated by Impeller with the bound filter texture size.
uniform vec2 u_size;
// Corner radius in filter pixels (clamped to half shortest side).
uniform float u_radius;
// Outer bevel width in filter pixels (e.g. 8dp * dpr, or 10dp * dpr on lens).
uniform float u_bevel;
// Bevel Snell refraction strength (0.0 disables distortion).
uniform float u_refraction;
// Edge-only RGB chromatic dispersion strength (0.0 disables dispersion).
uniform float u_dispersion;
// Glass tint fill RGBA (straight alpha).
uniform vec4 u_tint;
// Directional Fresnel specular rim intensities (top-left primary, bottom-right secondary).
uniform float u_rim_top_left;
uniform float u_rim_bottom_right;
// Subtle top inner luminous sheen intensity.
uniform float u_inner_sheen;
// 1.0 in OLED dark mode, 0.0 in light mode.
uniform float u_is_dark;

// Automatically bound by Impeller to the pre-blurred backdrop input texture.
uniform sampler2D u_texture;

out vec4 frag_color;

// Fast C2-continuous superellipse (n = 4) rounded rectangle SDF without pow().
float sdSuperellipseBox(vec2 p, vec2 halfSize, float radius) {
  vec2 q = abs(p) - (halfSize - vec2(radius));
  vec2 m = max(q, vec2(0.0));
  float cornerDist = 0.0;
  if (m.x > 0.0 || m.y > 0.0) {
    float invR = 1.0 / max(radius, 1.0);
    vec2 n = m * invR;
    vec2 n2 = n * n;
    cornerDist = sqrt(sqrt(n2.x * n2.x + n2.y * n2.y)) * max(radius, 1.0);
  }
  return cornerDist + min(max(q.x, q.y), 0.0) - radius;
}

vec4 sampleBackdrop(vec2 uv) {
  vec2 clamped = clamp(uv, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  clamped.y = 1.0 - clamped.y;
#endif
  return texture(u_texture, clamped);
}

void main() {
  vec2 safeSize = max(u_size, vec2(1.0));
  vec2 pos = FlutterFragCoord().xy;
  vec2 uv = pos / safeSize;

  vec2 halfSize = safeSize * 0.5;
  float r = clamp(u_radius, 0.0, min(halfSize.x, halfSize.y));
  float bevel = clamp(u_bevel, 1.0, max(1.0, min(halfSize.x, halfSize.y) * 0.45));

  vec2 p = pos - halfSize;
  float d = sdSuperellipseBox(p, halfSize, r);

  // Edge factor is 0.0 across the entire interior reading area and ramps
  // smoothly from 0.0 -> 1.0 across the outer bevel band.
  float edgeFactor = smoothstep(-bevel, 0.0, d);

  vec4 backdrop;
  vec2 grad = vec2(0.0, -1.0);

  if (edgeFactor > 0.001) {
    // Outward normal via 1px central differences only inside the bevel band.
    const float eps = 1.0;
    float dx = sdSuperellipseBox(p + vec2(eps, 0.0), halfSize, r) -
               sdSuperellipseBox(p - vec2(eps, 0.0), halfSize, r);
    float dy = sdSuperellipseBox(p + vec2(0.0, eps), halfSize, r) -
               sdSuperellipseBox(p - vec2(0.0, eps), halfSize, r);
    vec2 rawGrad = vec2(dx, dy);
    float gradLen = length(rawGrad);
    if (gradLen > 1e-4) {
      grad = rawGrad / gradLen;
    }

    // Smooth Hermite bevel curvature profile for Snell UV displacement.
    float curve = edgeFactor * edgeFactor * (3.0 - 2.0 * edgeFactor);
    vec2 refrOffset = -grad * (curve * u_refraction * bevel) / safeSize;

    // Subtle chromatic dispersion strictly restricted to outer 65% of bevel.
    float dispBand = smoothstep(0.35, 1.0, edgeFactor) * u_dispersion;
    if (dispBand > 0.0005 && u_refraction > 0.0005) {
      vec4 sampleR = sampleBackdrop(uv + refrOffset * (1.0 + dispBand));
      vec4 sampleG = sampleBackdrop(uv + refrOffset);
      vec4 sampleB = sampleBackdrop(uv + refrOffset * (1.0 - dispBand));
      backdrop = vec4(sampleR.r, sampleG.g, sampleB.b, sampleG.a);
    } else {
      backdrop = sampleBackdrop(uv + refrOffset);
    }
  } else {
    // Interior fast path: single texture fetch, zero distortion.
    backdrop = sampleBackdrop(uv);
  }

  // Un-premultiply backdrop cleanly before straight-alpha tint composition.
  vec3 bgStraight = backdrop.a > 0.001 ? (backdrop.rgb / backdrop.a) : backdrop.rgb;
  vec3 composed = mix(bgStraight, u_tint.rgb, u_tint.a);

  // Subtle top inner luminous sheen (reduces linearly away from top edge).
  float topSheen = (1.0 - smoothstep(0.0, 0.40, uv.y)) *
                   u_inner_sheen *
                   (1.0 - 0.45 * edgeFactor);
  composed += vec3(1.0) * topSheen;

  // Directional top-left / bottom-right Fresnel specular rim (1.5px band).
  if (edgeFactor > 0.001) {
    float rimBand = 1.0 - smoothstep(0.0, 1.6, abs(d + 0.55));
    // Virtual key light from top-left (in top-left screen coordinates).
    vec2 keyLight = normalize(vec2(-0.52, -0.85));
    float dirAlign = dot(grad, keyLight);
    float tlCatch = pow(clamp(dirAlign, 0.0, 1.0), 3.0);
    float brCatch = pow(clamp(-dirAlign, 0.0, 1.0), 3.0);

    // Schlick Fresnel approximation (R0 = 0.04).
    float fresnel = 0.04 + 0.96 * edgeFactor * edgeFactor * edgeFactor;
    float baseRim = mix(
      u_rim_bottom_right,
      u_rim_top_left,
      smoothstep(-0.35, 0.65, dirAlign)
    );
    float rimStrength = rimBand * (
      baseRim * (0.68 + 0.32 * fresnel) +
      tlCatch * u_rim_top_left * 0.28 +
      brCatch * u_rim_bottom_right * 0.24
    );

    // Crisp silver-white Fresnel catchlight; slightly cooler on OLED dark.
    vec3 rimTint = mix(vec3(1.0), vec3(0.96, 0.98, 1.0), u_is_dark);
    composed += rimTint * rimStrength;
  }

  float outAlpha = clamp(max(backdrop.a, u_tint.a), 0.0, 1.0);
  frag_color = vec4(clamp(composed, 0.0, 1.0) * outAlpha, outAlpha);
}
