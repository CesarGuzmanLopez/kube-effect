// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-2.0-or-later
//
// GPU waves over the BASE polar grid: waterGeometry.js builds the flat grid +
// skirt with the tilt baked in (uv0.x = edge-fade weight, uv0.y = surface flag).
// The fade weight matches waterGeometry.edgeFade, so the rim stays exact and the
// contact line slides; the skirt (flag 0) is never displaced. Uniforms come from
// the QML properties of the CustomMaterial (same names).

VARYING vec2 vFadeFlag;
VARYING vec3 vLocalPos;

void MAIN()
{
    vFadeFlag = UV0;
    vLocalPos = VERTEX;
    float rc = max(uCharRadius, 1.0);
    float w = UV0.x * UV0.y;
    if (w > 0.0) {
        float k1 = 11.0 / rc;
        float k2 = 9.0 / rc;
        float k3 = 13.0 / rc;
        float p1 = k1 * VERTEX.x + 2.1 * uPhase;
        float p2 = k2 * VERTEX.z + 1.7 * uPhase;
        float p3 = k3 * (VERTEX.x * 0.6 + VERTEX.z * 0.8) + 2.6 * uPhase;
        float h = (sin(p1) + sin(p2) + sin(p3)) / 3.0;
        VERTEX.y += uWaveAmp * w * h;
        // Analytic wave normal perturbation (the tilt is already in NORMAL).
        float dx = (k1 * cos(p1) + k3 * 0.6 * cos(p3)) / 3.0;
        float dz = (k2 * cos(p2) + k3 * 0.8 * cos(p3)) / 3.0;
        vec3 n = NORMAL;
        n.x -= uWaveAmp * w * dx;
        n.z -= uWaveAmp * w * dz;
        NORMAL = normalize(n);
        float epsY = min(max(0.5, 0.002 * rc), 0.25 * uHalfHeight);
        VERTEX.y = clamp(VERTEX.y, -uHalfHeight + epsY, uHalfHeight - epsY);
    }
}
