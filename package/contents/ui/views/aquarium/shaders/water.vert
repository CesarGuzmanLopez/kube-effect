// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later

// Atlantis water vertex swell: one large directional swell, one medium wave
// and one short detail sine. Uniforms come from atlantisWater.js
// waveUniforms(); UV1.x carries the wall attenuation baked by
// AtlantisWaterMesh, and waveBound is the JS amplitude ceiling. Vertical
// displacement only (the sheet stays level), with a small Fresnel term and
// the local slope for the fragment stage.

VARYING vec2 vUv;
VARYING float vFresnel;
VARYING vec2 vSlope;

void MAIN()
{
    float phase0 = waveK.x * (waveDirX.x * VERTEX.x + waveDirZ.x * VERTEX.z)
        - waveOmega.x * waveTime + wavePhase.x;
    float phase1 = waveK.y * (waveDirX.y * VERTEX.x + waveDirZ.y * VERTEX.z)
        - waveOmega.y * waveTime + wavePhase.y;
    float phase2 = waveK.z * (waveDirX.z * VERTEX.x + waveDirZ.z * VERTEX.z)
        - waveOmega.z * waveTime + wavePhase.z;

    float height = waveA.x * sin(phase0) + waveA.y * sin(phase1)
        + waveA.z * sin(phase2);
    float slopeX = waveA.x * waveK.x * waveDirX.x * cos(phase0)
        + waveA.y * waveK.y * waveDirX.y * cos(phase1)
        + waveA.z * waveK.z * waveDirX.z * cos(phase2);
    float slopeZ = waveA.x * waveK.x * waveDirZ.x * cos(phase0)
        + waveA.y * waveK.y * waveDirZ.y * cos(phase1)
        + waveA.z * waveK.z * waveDirZ.z * cos(phase2);

    float atten = UV1.x;
    float y = clamp(height * atten, -waveBound, waveBound);
    VERTEX.y += y;
    // A custom vertex shader must write POSITION: without it the sheet draws
    // nothing (Qt Quick 3D does not run the default vertex pipeline here).
    POSITION = MODELVIEWPROJECTION_MATRIX * vec4(VERTEX, 1.0);

    vUv = UV0 * textureScale + textureOffset;

    // Attenuated slope for the fragment shading (same factor as the height).
    vSlope = vec2(slopeX, slopeZ) * atten;

    vec3 localNormal = normalize(NORMAL + vec3(-slopeX * atten, 0.0, -slopeZ * atten));
    vec3 worldPos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec3 worldNormal = normalize(NORMAL_MATRIX * localNormal);
    vec3 viewDir = normalize(CAMERA_POSITION - worldPos);
    vFresnel = pow(1.0 - clamp(abs(dot(worldNormal, viewDir)), 0.0, 1.0), 5.0);
}
