/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Face material for the Burn open/close transition: unshaded CustomMaterial
// sampling the face grab texture with a procedural noise dissolve and an ember
// edge. Mirrors the face's Mask/Blend branch and alphaCutoff; only active
// while the transition runs (the normal PrincipledMaterial returns at rest).

import QtQuick
import QtQuick3D

CustomMaterial {
  id: burnMat

  property Texture captureTexture: null
  property real burnProgress: 1
  property real materialOpacity: 1
  property real alphaCutoff: 0.5
  // Failure hook for the scene fallback: a shader/creation failure flips this
  // state and emits failure once; CubeFace then drops back to Glide.
  property bool failed: false
  signal failure(string reason)
  function markFailed(reason) {
    if (burnMat.failed) {
      return;
    }
    burnMat.failed = true;
    burnMat.failure(typeof reason === "string" && reason.length > 0 ? reason : "burn material failed");
  }
  Component.onCompleted: {
    if (burnMat.vertexShader.toString().length === 0 || burnMat.fragmentShader.toString().length === 0) {
      burnMat.markFailed("burn shader unavailable");
    }
  }
  // 1 = Mask-equivalent (cutoff + depth write), 0 = Blend-equivalent.
  property real masked: 1
  property TextureInput colorMap: TextureInput {
    texture: burnMat.captureTexture
  }

  shadingMode: CustomMaterial.Unshaded
  sourceBlend: burnMat.masked > 0.5 ? CustomMaterial.NoBlend : CustomMaterial.SrcAlpha
  destinationBlend: burnMat.masked > 0.5 ? CustomMaterial.NoBlend : CustomMaterial.OneMinusSrcAlpha
  depthDrawMode: burnMat.masked > 0.5 ? Material.AlwaysDepthDraw : Material.OpaqueOnlyDepthDraw
  cullMode: Material.NoCulling
  vertexShader: "../shaders/burn.vert"
  fragmentShader: "../shaders/burn.frag"
}
