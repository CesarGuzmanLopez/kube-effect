/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Window slab geometry of one LayerQuad: the flat front cover, the bent
// patch front cover and rim, and the four folded SlabWall edges. Extracted so
// LayerQuad keeps only placement, capture state and material selection.

import QtQuick
import QtQuick3D

import "../cube"

Node {
  id: slab

  property QtObject desktop: null
  property QtObject window: null
  property bool slabOn: false
  property bool bent: false
  property real slabThickness: 0
  property bool edgeColorOn: false
  property color edgeColor: "#8c8c8c"
  property bool edgeDepthWrite: true
  property real layerOpacity: 1
  property var captureTexture: null
  property real faceWidth: 0
  property real faceHeight: 0
  property var slabFrontGeometry: null
  property var slabRimGeometry: null
  property Material coverMaterial: null
  property PrincipledMaterial edgeMat: null
  property PrincipledMaterial rimMat: null

  // Slab front cover of a FLAT quad: the root is the rear cover; this copy
  // rides the slab depth in front of it (the root keeps z scale 1 on the
  // plane, so local z is px). Same material and pick identity as the rear. A
  // bent quad uses the patch-shaped cover below instead.
  Model {
    property QtObject desktop: slab.desktop
    property QtObject window: slab.window

    visible: slab.slabOn && !slab.bent
    source: "#Rectangle"
    position: Qt.vector3d(0, 0, slab.slabThickness)
    scale: Qt.vector3d(1, 1, 1)
    pickable: true
    castsShadows: false
    receivesShadows: false
    materials: [slab.coverMaterial]
  }

  // Bent slab front cover: the patch pushed out along its own normals, so it
  // keeps the curve of the rear cover without a new UV frame (same capture,
  // same material).
  Model {
    property QtObject desktop: slab.desktop
    property QtObject window: slab.window

    visible: slab.slabOn && slab.bent && slab.slabFrontGeometry !== null
    source: ""
    geometry: slab.slabFrontGeometry
    scale: Qt.vector3d(1, 1, 1)
    pickable: true
    castsShadows: false
    receivesShadows: false
    materials: [slab.coverMaterial]
  }

  // Bent slab edge walls: the boundary loop of the patch extruded along the
  // vertex normals (no corners to fold, so the four SlabWall rectangles below
  // stay flat-only). Same edge treatment as those: the folded capture stripe
  // over rimMat (Blend always, never the covers' Mask), or one flat edge
  // colour through edgeMat.
  Model {
    property QtObject desktop: slab.desktop
    property QtObject window: slab.window

    visible: slab.slabOn && slab.bent && slab.slabRimGeometry !== null
    source: ""
    geometry: slab.slabRimGeometry
    scale: Qt.vector3d(1, 1, 1)
    pickable: true
    castsShadows: false
    receivesShadows: false
    materials: [slab.edgeColorOn ? slab.edgeMat : slab.rimMat]
  }

  SlabWall {
    edge: "left"
    visible: slab.slabOn && !slab.bent
    solidColor: slab.edgeColorOn
    depthWrite: slab.edgeDepthWrite
    captureTexture: slab.captureTexture
    faceWidth: slab.faceWidth
    faceHeight: slab.faceHeight
    thickness: slab.slabThickness
    desktop: slab.desktop
    window: slab.window
    wallPickable: true
    materialOpacity: slab.layerOpacity
    materialColor: slab.edgeColorOn ? slab.edgeColor : "#8c8c8c"
    materialAlphaMode: PrincipledMaterial.Blend
    materialCullMode: Material.NoCulling
  }

  SlabWall {
    edge: "right"
    visible: slab.slabOn && !slab.bent
    solidColor: slab.edgeColorOn
    depthWrite: slab.edgeDepthWrite
    captureTexture: slab.captureTexture
    faceWidth: slab.faceWidth
    faceHeight: slab.faceHeight
    thickness: slab.slabThickness
    desktop: slab.desktop
    window: slab.window
    wallPickable: true
    materialOpacity: slab.layerOpacity
    materialColor: slab.edgeColorOn ? slab.edgeColor : "#8c8c8c"
    materialAlphaMode: PrincipledMaterial.Blend
    materialCullMode: Material.NoCulling
  }

  SlabWall {
    edge: "top"
    visible: slab.slabOn && !slab.bent
    solidColor: slab.edgeColorOn
    depthWrite: slab.edgeDepthWrite
    captureTexture: slab.captureTexture
    faceWidth: slab.faceWidth
    faceHeight: slab.faceHeight
    thickness: slab.slabThickness
    desktop: slab.desktop
    window: slab.window
    wallPickable: true
    materialOpacity: slab.layerOpacity
    materialColor: slab.edgeColorOn ? slab.edgeColor : "#8c8c8c"
    materialAlphaMode: PrincipledMaterial.Blend
    materialCullMode: Material.NoCulling
  }

  SlabWall {
    edge: "bottom"
    visible: slab.slabOn && !slab.bent
    solidColor: slab.edgeColorOn
    depthWrite: slab.edgeDepthWrite
    captureTexture: slab.captureTexture
    faceWidth: slab.faceWidth
    faceHeight: slab.faceHeight
    thickness: slab.slabThickness
    desktop: slab.desktop
    window: slab.window
    wallPickable: true
    materialOpacity: slab.layerOpacity
    materialColor: slab.edgeColorOn ? slab.edgeColor : "#8c8c8c"
    materialAlphaMode: PrincipledMaterial.Blend
    materialCullMode: Material.NoCulling
  }
}
