// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later

// Window-layer wobble fragment: samples the layer's shared window capture.
// Custom materials ignore Texture UV transforms and the sourceItem V flip, so
// the crop (uvOffset/uvScale from bboxToUv) and the 1 - v orientation are
// applied here. masked mirrors the PrincipledMaterial Mask/Blend branch:
// alpha cutoff with depth writes at rest, plain alpha blending while faded.

VARYING vec2 vUv;

void MAIN()
{
    vec2 uv = vec2(vUv.x * uvScale.x + uvOffset.x, 1.0 - (vUv.y * uvScale.y + uvOffset.y));
    vec4 c = texture(colorMap, uv);
    float a = c.a * materialOpacity;
    if (masked > 0.5 && a < alphaCutoff) {
        discard;
    }
    FRAGCOLOR = vec4(c.rgb, a);
}
