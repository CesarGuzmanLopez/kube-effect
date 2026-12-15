// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later

// Open/close Burn transition: procedural two-octave noise dissolves the face
// grab at burnProgress (0 = gone, 1 = whole) with an ember edge. No external
// assets; the face capture is sampled with the sourceItem V flip custom
// materials require. masked mirrors the face material: alpha cutoff at rest
// (Mask), alpha blending while faded.

VARYING vec2 vUv;

float hash21(vec2 p)
{
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float valueNoise(vec2 p)
{
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void MAIN()
{
    vec4 c = texture(colorMap, vec2(vUv.x, 1.0 - vUv.y));
    float a = c.a * materialOpacity;
    if (masked > 0.5 && a < alphaCutoff) {
        discard;
    }
    float n = valueNoise(vUv * 7.0) * 0.65 + valueNoise(vUv * 19.0) * 0.35;
    float threshold = burnProgress * 1.08;
    if (n > threshold) {
        discard;
    }
    float edge = 1.0 - smoothstep(0.0, 0.12, threshold - n);
    vec3 ember = vec3(1.0, 0.42, 0.06);
    vec3 rgb = mix(c.rgb, ember, clamp(edge * 0.85, 0.0, 1.0));
    FRAGCOLOR = vec4(rgb, a);
}
