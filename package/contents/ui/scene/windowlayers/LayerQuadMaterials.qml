/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Materials of one window layer: the unlit capture front, the optional
// WindowWobble CustomMaterial (created only while active), the flat edge tint
// and the bent rim material. Extracted from LayerQuad so the quad keeps only
// placement and wiring.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

QtObject {
  id: materials

  property Texture captureTexture: null
  property bool wobbleOn: false
  property real wobbleTime: 0
  property real layerOpacity: 1
  property bool cropped: false
  property var texUv: null
  property color edgeColor: "#8c8c8c"
  property bool edgeDepthWrite: true
  // Parent for the dynamically created WobbleMaterial (the LayerQuad root).
  property var creationParent: null

  // Normal material: unlit capture, two-sided (a flat quad from behind is the
  // same window), cropped to the visible body. Its baseColorMap is the ONE
  // Texture per layer: the slab walls share the same object and supply their
  // own UVs (see SlabWall). WindowWobble off keeps this material exactly.
  property PrincipledMaterial frontMat: PrincipledMaterial {
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    // Mask at layerOpacity >= 0.99 (depth writes settle the overlap), below
    // that Blend with the fade.
    alphaMode: materials.layerOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    // Pinned explicitly: never rely on a Qt default moving the edge.
    alphaCutoff: 0.5
    opacity: materials.layerOpacity
    baseColorMap: materials.captureTexture
  }

  // WindowWobble on: same capture, Mask/Blend branch and alphaCutoff through
  // a CustomMaterial (wobble.vert/.frag). Only the covers (front/rear/slab
  // fronts) use it; SlabWall and the bent rim keep the solid edge untouched.
  // The material is instantiated ONLY while wobble is active on this quad;
  // with WindowWobble off nothing extra exists (no CustomMaterial, no shader).
  property WobbleMaterial wobbleMat: null
  function syncWobbleMaterial() {
    if (materials.wobbleOn) {
      if (materials.wobbleMat !== null) {
        return;
      }
      try {
        const created = materials.wobbleComponent.createObject(materials.creationParent);
        if (created !== null && created !== undefined) {
          materials.wobbleMat = created;
        }
      } catch (error) {
        materials.wobbleMat = null;
      }
      return;
    }
    if (materials.wobbleMat !== null) {
      const old = materials.wobbleMat;
      materials.wobbleMat = null;
      old.destroy();
    }
  }
  property Component wobbleComponent: Component {
    WobbleMaterial {
      captureTexture: materials.captureTexture
      wobbleTime: materials.wobbleTime
      uvOffset: materials.cropped ? Qt.vector2d(materials.texUv.u0, materials.texUv.v0) : Qt.vector2d(0, 0)
      uvScale: materials.cropped ? Qt.vector2d(materials.texUv.su, materials.texUv.sv) : Qt.vector2d(1, 1)
      materialOpacity: materials.layerOpacity
      masked: materials.layerOpacity < 0.99 ? 0 : 1
      alphaCutoff: 0.5
    }
  }
  onWobbleOnChanged: materials.syncWobbleMaterial()
  Component.onCompleted: materials.syncWobbleMaterial()
  readonly property Material coverMaterial: materials.wobbleOn && materials.wobbleMat !== null ? materials.wobbleMat : materials.frontMat

  // Flat edge tint of a bent slab (WindowLayerEdgeColorOn): unlit and
  // two-sided like the folded SlabWall, so the rim reads as the same edge.
  property PrincipledMaterial edgeMat: PrincipledMaterial {
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    // Always Blend: the edge never masks (see SlabWall's alpha rule).
    alphaMode: PrincipledMaterial.Blend
    // The solid-edge switch: writing depth on a blended surface can reorder
    // quads stacked very close and can hide floor-mirror content, so it stays
    // a switch (WindowLayerEdgeSolid, factory on).
    depthDrawMode: materials.edgeDepthWrite ? Material.AlwaysDepthDraw : Material.OpaqueOnlyDepthDraw
    opacity: materials.layerOpacity
    baseColor: materials.edgeColor
  }
  // Bent rim material when the edge keeps the capture: the front cover's
  // texture and the same window opacity, but always Blend so the boundary
  // loop samples the border without a cutoff punching holes.
  property PrincipledMaterial rimMat: PrincipledMaterial {
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Blend
    // Same depth rule as the flat walls (see edgeMat).
    depthDrawMode: materials.edgeDepthWrite ? Material.AlwaysDepthDraw : Material.OpaqueOnlyDepthDraw
    opacity: materials.layerOpacity
    baseColorMap: materials.frontMat.baseColorMap
  }
}
