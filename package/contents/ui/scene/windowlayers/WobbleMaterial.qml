/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Window-layer wobble material: unshaded CustomMaterial over the same window
// capture as the layer's PrincipledMaterial, with the Mask/Blend branch
// mirrored by sourceBlend/destinationBlend and a fragment cutoff. Loaded only
// while WindowWobble is active on this quad, so the default render stays on
// the untouched PrincipledMaterial path.

import QtQuick
import QtQuick3D

import "../../domain/common/geometry/wobble.js" as Wobble

CustomMaterial {
  id: wobbleMat

  property Texture captureTexture: null
  property real wobbleTime: 0
  property real wobbleAmp: Wobble.WOBBLE_AMPLITUDE_PX
  property real wobbleSpeed: Wobble.WOBBLE_SPEED
  property real wobbleFreqU: Wobble.WOBBLE_FREQ_U
  property real wobbleFreqV: Wobble.WOBBLE_FREQ_V
  property vector2d uvOffset: Qt.vector2d(0, 0)
  property vector2d uvScale: Qt.vector2d(1, 1)
  property real materialOpacity: 1
  property real alphaCutoff: 0.5
  // 1 = Mask-equivalent (cutoff + depth write), 0 = Blend-equivalent.
  property real masked: 1
  property TextureInput colorMap: TextureInput {
    texture: wobbleMat.captureTexture
  }

  shadingMode: CustomMaterial.Unshaded
  sourceBlend: wobbleMat.masked > 0.5 ? CustomMaterial.NoBlend : CustomMaterial.SrcAlpha
  destinationBlend: wobbleMat.masked > 0.5 ? CustomMaterial.NoBlend : CustomMaterial.OneMinusSrcAlpha
  depthDrawMode: wobbleMat.masked > 0.5 ? Material.AlwaysDepthDraw : Material.OpaqueOnlyDepthDraw
  cullMode: Material.NoCulling
  vertexShader: "../shaders/wobble.vert"
  fragmentShader: "../shaders/wobble.frag"
}
