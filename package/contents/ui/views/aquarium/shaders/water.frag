// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later

// Atlantis water fragment: unshaded base-colour tint multiplied by the
// scrolling tile and a subtle additive Fresnel highlight (base colour path
// unchanged). Alpha is the KCM opacity times the mirror strength.

VARYING vec2 vUv;
VARYING float vFresnel;

void MAIN()
{
    vec4 tex = texture(colorMap, vUv);
    vec3 rgb = tex.rgb * baseTint.rgb;
    rgb += vec3(fresnelStrength * vFresnel);
    FRAGCOLOR = vec4(rgb, tex.a * surfaceOpacity);
}
