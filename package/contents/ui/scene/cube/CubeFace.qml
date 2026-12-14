/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../camera"
import "../windowlayers"

// One face + its window layers: the root Node carries only the placement
// transform, so the stack rises along the face normal (+z). The scale lives
// on the face Model, so quads apply their own px scale once.
Node {
  id: faceRoot

  required property QtObject desktop
  required property int index
  required property size faceSize
  // Screen identity from Cube: DesktopView must not resolve the target
  // screen through dynamic scope.
  required property string screenName
  required property rect screenGeometry
  // One shared WindowModel for all faces: the grab and layer filters both
  // read it instead of owning one each.
  property var windowModel: null
  // Cube-computed scale for the face Model: size/100 on polygon/sheet, 1
  // on the drum (the arc mesh is already in face units).
  property vector3d faceScale: Qt.vector3d(1, 1, 1)
  // Grab LOD (1, 0.5 or 0.25): only the grab texture shrinks; face, quads
  // and caps keep faceSize.
  property real grabScale: 1
  // Diagnostic frames: blue desktop + green windows inside this face's grab.
  property bool diagnosticFrame: false
  // Animated by ScreenView. alphaMode states the intent explicitly: Mask
  // at rest writes depth (nothing paints over the face), Blend below 0.99
  // fades while turning. alphaCutoff is pinned: Qt's default moves the edge.
  property real faceOpacity: 1
  // Shared arc/globe mesh or null = flat rectangle; Qt wants an empty
  // source with custom geometry.
  property Geometry cylinderMesh: null
  // Window slab depth in px (resolved in Cube): forwarded to the window
  // layers only; the face itself stays flat at z=0.
  property real windowLayerThickness: 0
  // Window slab edge treatment (resolved in Cube): a flat tint instead of the
  // folded capture stripe, and the depth write that makes the edge read
  // solid; both forwarded to the layers untouched.
  property bool layerEdgeColorOn: false
  property color layerEdgeColor: "#8c8c8c"
  property bool layerEdgeDepthWrite: true
  // NoCulling always (the inner wall shows through the gaps);
  // Cube.faceCullMode is the single source.
  property int cullMode: Material.NoCulling
  // Window layers, resolved in Cube (LOD, gap, plate alpha; depth budget
  // in layerGeometry.js). layersActive false = zero nodes.
  property bool layersActive: false
  property real layerGap: 30
  property real layerPlateOpacity: 0
  // Calibration seam: null at runtime; a test stub injects a contentRect.
  property var layerBboxProbe: null
  // Pile opacity (1 at rest, animated in ScreenView). The face material
  // never reads it: face rendering stays independent of the layers.
  property real layerOpacity: 1
  // Surface the quads follow while WindowLayerDeform is on ("sphere",
  // "cylinder", "star", else "flat") plus the shape numbers it needs; with
  // deform off every quad stays on the tangent plane at the face centre.
  property string layerSurface: "flat"
  property bool layerDeform: true
  property real layerSphereRadius: 0
  property real layerBandHalfSpan: 0
  property real layerCylinderRadius: 0
  property bool layerStarPoint: false
  property real layerStarAngle: 0

  // Face grab of the desktop minus the layered windows (wId = "" marks
  // holes). pickable + desktop on the hit Model for ScreenView's click.
  Model {
    id: face

    // Re-exposed for picking (the root Node receives the role injection).
    property QtObject desktop: faceRoot.desktop

    scale: faceRoot.faceScale
    pickable: true
    source: faceRoot.cylinderMesh === null ? "#Rectangle" : ""
    geometry: faceRoot.cylinderMesh
    materials: [
      PrincipledMaterial {
        cullMode: faceRoot.cullMode
        lighting: PrincipledMaterial.NoLighting
        alphaMode: faceRoot.faceOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
        alphaCutoff: 0.5
        opacity: faceRoot.faceOpacity
        baseColorMap: Texture {
          id: faceGrabTexture
          sourceItem: DesktopView {
            id: faceGrab
            desktop: faceRoot.desktop
            screenName: faceRoot.screenName
            screenGeometry: faceRoot.screenGeometry
            windowModel: faceRoot.windowModel
            width: faceRoot.faceSize.width * faceRoot.grabScale
            height: faceRoot.faceSize.height * faceRoot.grabScale
            grabScale: faceRoot.grabScale
            diagnosticFrame: faceRoot.diagnosticFrame
            // From the layers' model data only: no binding cycle.
            layeredIds: faceLayers.layeredIds
          }
        }
      }
    ]
  }

  WindowLayers {
    id: faceLayers
    desktop: faceRoot.desktop
    faceSize: faceRoot.faceSize
    screenName: faceRoot.screenName
    screenGeometry: faceRoot.screenGeometry
    windowModel: faceRoot.windowModel
    diagnosticFrame: faceRoot.diagnosticFrame
    active: faceRoot.layersActive
    windowLayerThickness: faceRoot.windowLayerThickness
    edgeColorOn: faceRoot.layerEdgeColorOn
    edgeColor: faceRoot.layerEdgeColor
    edgeDepthWrite: faceRoot.layerEdgeDepthWrite
    layerGap: faceRoot.layerGap
    plateOpacity: faceRoot.layerPlateOpacity
    layerOpacity: faceRoot.layerOpacity
    bboxProbe: faceRoot.layerBboxProbe
    surface: faceRoot.layerSurface
    deform: faceRoot.layerDeform
    sphereRadius: faceRoot.layerSphereRadius
    bandHalfSpan: faceRoot.layerBandHalfSpan
    cylinderRadius: faceRoot.layerCylinderRadius
    starPoint: faceRoot.layerStarPoint
    starAngle: faceRoot.layerStarAngle
  }

  // --- mirror feed --------------------------------------------------
  // FloorMirror reuses the SAME grab Texture (one capture, two consumers)
  // plus the face's placement/scale/mesh: the real geometry flipped about
  // the floor plane.
  readonly property alias mirrorTexture: faceGrabTexture
  readonly property vector3d mirrorModelScale: face.scale
  readonly property string mirrorModelSource: face.source
  readonly property Geometry mirrorModelGeometry: face.geometry

  // --- live-state accessors ---
  readonly property QtObject windowLayers: faceLayers
}
