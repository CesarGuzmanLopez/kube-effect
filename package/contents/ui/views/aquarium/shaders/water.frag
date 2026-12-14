// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later

// Atlantis water fragment: unshaded base-colour tint multiplied by the
// scrolling tile, a subtle slope-based brightness modulation (flat stays
// 1.0, tint hue and alpha untouched) and a subtle additive Fresnel highlight.
// Alpha is the KCM opacity times the mirror strength.

VARYING vec2 vUv;
VARYING float vFresnel;
VARYING vec2 vSlope;

void MAIN()
{
    vec4 tex = texture(colorMap, vUv);
    float relief = clamp(vSlope.x * 0.65 + vSlope.y * 0.45, -1.0, 1.0);
    vec3 rgb = tex.rgb * baseTint.rgb * (1.0 + 0.25 * relief);
    rgb += vec3(fresnelStrength * vFresnel);
    FRAGCOLOR = vec4(rgb, tex.a * surfaceOpacity);
}
