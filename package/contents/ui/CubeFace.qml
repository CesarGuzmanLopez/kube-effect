/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick3D

// One face node + its window layers (ADR-028: stack travels outwards).
// The root Node carries ONLY the placement transform (ADR-026); face Model
// and quads inherit it, so the stack rises along the face normal (+z).
// The SCALE lives on the face Model, not the root: quads apply their own
// px scale without double-multiplying (polygon/sheet size/100; drum 1 for
// the arc mesh but quads always size/100, ADR-028 rule 6).
Node {
  id: faceRoot

  required property QtObject desktop
  required property int index
  required property size faceSize
  // Screen identity from Cube (ADR-022): DesktopView must not resolve
  // ScreenView.targetScreen through dynamic scope.
  required property string screenName
  required property rect screenGeometry
  // The face Model's own scale (see the node comment above); the Cube
  // delegate computes it.
  property vector3d faceScale: Qt.vector3d(1, 1, 1)
  // Face opacity (ADR-021), animated by ScreenView. The render pass is
  // EXPLICIT (ADR-026): PrincipledMaterial does not flag transparency from
  // baseColorMap, so alphaMode states the intent — Blend while turning
  // (< 0.99, centroid sort), Mask at rest ONLY for curved faces (kept
  // pixels write depth; below-cutoff pixels keep the alpha holes). Opaque
  // would paint the holes BLACK. Polygon/sheet stay Blend at rest: Mask
  // would hard-cut shadows/AA edges and snap semi-transparent windows
  // solid. alphaCutoff pinned: Qt's default could move the hard edge.
  property real faceOpacity: 1
  // cos(face normal vs live yaw), from Cube: rim sides fade with it
  // (slabFacing) so no dark side floats alone on edge-on faces.
  property real faceFacing: 1
  // Shared arc mesh (ADR-025) or null = flat rectangle; Qt requires an
  // empty source with custom geometry, hence the switch.
  property Geometry cylinderMesh: null
  // NoCulling always (ADR-023 inner wall); Cube.faceCullMode is the single
  // source. Overlap is paint order, not culling.
  property int cullMode: Material.NoCulling
  // Window layers (ADR-028), resolved in Cube: LOD decision, step request,
  // plate alpha; budget = fixed cap in layerGeometry.js. layersActive
  // false = zero nodes, empty layeredIds, pixel parity.
  property bool layersActive: false
  property real layerGap: 120
  property real layerPlateOpacity: 0.25
  // Slab forwarding (ADR-028): resolved request + colour + shared box
  // (null = flat quad). WindowLayers derives the effective thickness.
  property real layerThickness: 24
  property color layerEdgeColor: "#141719"
  // Shadow band (0-120 px), clamped by Cube.
  property real layerShadow: 0
  // Diagnostic marker; false = zero nodes.
  property bool layerMarker: false
  property var layerRimMode: 0
  property var layerRimPercent: 100
  // Dotted-diagonals mesh (same holder as the box; null = dots only).
  property Geometry layerDashMesh: null
  property Geometry slabBox: null
  // Calibration seam (check-layers only; null at runtime).
  property var layerBboxProbe: null
  // Pile opacity (rotation key while turning, 1 at rest), animated in
  // ScreenView. The face material NEVER reads it (face parity contract).
  property real layerOpacity: 1

  // Face grab of the desktop minus the layered windows (wId = "" holes,
  // ADR-028). pickable + desktop on the hit Model for ScreenView's click.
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
        alphaMode: faceRoot.faceOpacity < 0.99 || faceRoot.cylinderMesh === null ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
        alphaCutoff: 0.5
        opacity: faceRoot.faceOpacity
        baseColorMap: Texture {
          id: faceGrabTexture
          sourceItem: DesktopView {
            id: faceGrab
            desktop: faceRoot.desktop
            screenName: faceRoot.screenName
            screenGeometry: faceRoot.screenGeometry
            width: faceRoot.faceSize.width
            height: faceRoot.faceSize.height
            // Layer set from the layers' MODEL DATA: no feedback into
            // layeredIds, no binding cycle.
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
    active: faceRoot.layersActive
    layerGap: faceRoot.layerGap
    plateOpacity: faceRoot.layerPlateOpacity
    layerOpacity: faceRoot.layerOpacity
    layerThickness: faceRoot.layerThickness
    edgeColor: faceRoot.layerEdgeColor
    layerShadow: faceRoot.layerShadow
    marker: faceRoot.layerMarker
    rimMode: faceRoot.layerRimMode
    rimPercent: faceRoot.layerRimPercent
    dashMesh: faceRoot.layerDashMesh
    slabBox: faceRoot.slabBox
    bboxProbe: faceRoot.layerBboxProbe
    faceFacing: faceRoot.faceFacing
  }

  // --- mirror feed (ADR-031 true mirror) -----------------------------------
  // FloorMirror reuses the SAME grab Texture (one capture, two consumers) and
  // the face's own placement/scale/mesh: the reflection is the real geometry
  // flipped about the floor plane, exact at any camera angle.
  readonly property alias mirrorTexture: faceGrabTexture
  readonly property vector3d mirrorModelScale: face.scale
  readonly property string mirrorModelSource: face.source
  readonly property Geometry mirrorModelGeometry: face.geometry

  // --- gate accessors (scripts/check-layers.py reads the live tree) --------
  readonly property QtObject windowLayers: faceLayers
  readonly property QtObject grab: faceGrab
  // Live face material: follows faceOpacity/mesh/cull only, never the
  // layer machinery (parity contract).
  readonly property string faceMatModeNow: face.materials[0].alphaMode === PrincipledMaterial.Mask ? "mask" : face.materials[0].alphaMode === PrincipledMaterial.Opaque ? "opaque" : face.materials[0].alphaMode === PrincipledMaterial.Blend ? "blend" : "unknown"
  readonly property real faceMatOpacityNow: face.materials[0].opacity
  readonly property real faceMatCutoffNow: face.materials[0].alphaCutoff
}
