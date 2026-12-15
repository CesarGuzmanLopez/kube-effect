// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later

// Open/close Burn transition: pass face UVs and the transformed position. The
// custom vertex pipeline must write POSITION or the face draws nothing.

VARYING vec2 vUv;

void MAIN()
{
    vUv = UV0;
    POSITION = MODELVIEWPROJECTION_MATRIX * vec4(VERTEX, 1.0);
}
