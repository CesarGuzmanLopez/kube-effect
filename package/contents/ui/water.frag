// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Translucent water tint, Unshaded (the scene has no guaranteed light): approx
// Fresnel (rim brighter and more opaque), specular from a FIXED light direction,
// and a soft procedural caustic shimmer (sines, no textures). Alpha blending is
// set on the CustomMaterial (SrcAlpha / OneMinusSrcAlpha). The mirror shares this
// material; its Fresnel is approximate under the negative scale (documented).

VARYING vec2 vFadeFlag;
VARYING vec3 vLocalPos;

void MAIN()
{
    vec3 N = normalize(NORMAL);
    vec3 V = normalize(VIEW_VECTOR);
    float fres = pow(1.0 - max(dot(N, V), 0.0), 3.0);
    vec3 L = normalize(vec3(0.3, 1.0, 0.4));
    vec3 H = normalize(V + L);
    float spec = pow(max(dot(N, H), 0.0), 64.0);
    float ca = sin(vLocalPos.x * 0.05 + uPhase * 1.3) * sin(vLocalPos.z * 0.05 - uPhase * 1.1);
    ca = (0.5 + 0.5 * ca) * vFadeFlag.y;
    vec3 col = uColor.rgb + vec3(fres * 0.25 + spec * 0.6 + ca * 0.06);
    float alpha = clamp(uAlpha * (0.6 + 0.5 * fres) + spec * 0.2, 0.0, 1.0);
    FRAGCOLOR = vec4(col, alpha);
}
