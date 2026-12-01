/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// GPU water material holder: ONE CustomMaterial compiling the TEXT shader
// snippets water.vert / water.frag at runtime (no .qsb, no build step). The
// vertex shader adds the waves + edge fade over the base grid; the fragment
// shader paints the translucent Fresnel/specular/caustic tint. Uniforms are the
// QML properties below (matched by name in GLSL), bound by Water.qml from the
// live physics. Loaded through a Loader source URL (isolation): if the material
// cannot load, Water.qml falls back to the PrincipledMaterial and the cube is
// untouched. Zero-size Item root: a Loader only loads Item-based components.

import QtQuick
import QtQuick3D

Item {
  id: shaderHolder

  visible: false
  width: 0
  height: 0

  property alias material: waterShaderMat

  CustomMaterial {
    id: waterShaderMat
    shadingMode: CustomMaterial.Unshaded
    vertexShader: "water.vert"
    fragmentShader: "water.frag"
    cullMode: Material.NoCulling
    sourceBlend: CustomMaterial.SrcAlpha
    destinationBlend: CustomMaterial.OneMinusSrcAlpha
    // Re-render every frame as the wave uniforms advance (otherwise the GPU
    // waves freeze at the first phase and the surface reads as static).
    alwaysDirty: true
    // Uniforms (names match the GLSL variables).
    property real uPhase: 0
    property real uWaveAmp: 0
    property real uCharRadius: 1
    property real uHalfHeight: 1
    property color uColor: "#1a6fa8"
    property real uAlpha: 0.45
  }
}
