/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis water material: unshaded CustomMaterial shared by the water sheet
// and the sparkle layer. The vertex shader owns the GPU swell; the fragment
// shader reproduces the PrincipledMaterial NoLighting look (tint times tile,
// opacity from the KCM and mirror strength) plus a subtle slope shading and
// Fresnel highlight.

import QtQuick
import QtQuick3D

CustomMaterial {
  id: material

  property color baseTint: "#ffffff"
  property real surfaceOpacity: 1
  property vector2d textureOffset: Qt.vector2d(0, 0)
  property vector2d textureScale: Qt.vector2d(1, 1)
  property real fresnelStrength: 0

  property real waveTime: 0
  property vector3d waveK: Qt.vector3d(1, 1, 1)
  property vector3d waveA: Qt.vector3d(0, 0, 0)
  property vector3d waveDirX: Qt.vector3d(1, 1, 1)
  property vector3d waveDirZ: Qt.vector3d(0, 0, 0)
  property vector3d waveOmega: Qt.vector3d(0, 0, 0)
  property vector3d wavePhase: Qt.vector3d(0, 0, 0)
  property real waveBound: 0
  property TextureInput colorMap: TextureInput {}

  shadingMode: CustomMaterial.Unshaded
  sourceBlend: CustomMaterial.SrcAlpha
  destinationBlend: CustomMaterial.OneMinusSrcAlpha
  cullMode: Material.NoCulling
  vertexShader: "shaders/water.vert"
  fragmentShader: "shaders/water.frag"
}
