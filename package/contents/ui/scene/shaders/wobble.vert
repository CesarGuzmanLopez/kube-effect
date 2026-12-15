// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later

// Window-layer wobble: a gentle sinusoidal displacement along local Z, which
// is world px for flat quads (scale z = 1) and bent patches (already in px).
// Phase matches domain/common/geometry/wobble.js wobbleOffset(). The custom
// vertex pipeline must write POSITION or the mesh draws nothing.

VARYING vec2 vUv;

void MAIN()
{
    float phase = (UV0.x * wobbleFreqU + UV0.y * wobbleFreqV) * 6.283185307179586 + wobbleTime * wobbleSpeed;
    vec3 pos = VERTEX;
    pos.z += sin(phase) * wobbleAmp;
    POSITION = MODELVIEWPROJECTION_MATRIX * vec4(pos, 1.0);
    vUv = UV0;
}
