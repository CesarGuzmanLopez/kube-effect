/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D

// One face node + its window layers (the stack travels outwards).
// The root Node carries ONLY the placement transform; face Model
// and quads inherit it, so the stack rises along the face normal (+z).
// The SCALE lives on the face Model, not the root: quads apply their own
// px scale without double-multiplying (polygon/sheet size/100; drum 1 for
// the arc mesh but quads always size/100).
Node {
  id: faceRoot

  required property QtObject desktop
  required property int index
  required property size faceSize
  // Screen identity from Cube: DesktopView must not resolve
  // ScreenView.targetScreen through dynamic scope.
  required property string screenName
  required property rect screenGeometry
  // Shared global window list from Cube (one WindowModel for all faces); the
  // grab filter and the layer filter both read it instead of owning one each.
  property var windowModel: null
  // The face Model's own scale (see the node comment above); the Cube
  // delegate computes it.
  property vector3d faceScale: Qt.vector3d(1, 1, 1)
  // Face-grab resolution LOD from Cube (1, 0.5 or 0.25): only the grab
  // texture shrinks. The pickable face, the window-layer quads and the caps
  // keep faceSize.
  property real grabScale: 1
  // Face opacity, animated by ScreenView. The render pass is EXPLICIT:
  // PrincipledMaterial does not flag transparency from baseColorMap, so
  // alphaMode states the intent. At rest EVERY shape is Mask (kept pixels
  // write depth, below-cutoff pixels keep the alpha holes): a Blend face
  // never writes depth, so the transparent sort painted the interior (a
  // fish near the face) OVER it even at opacity 1. While turning (< 0.99)
  // it is Blend, painted after the opaque pass, so the interior can never
  // land on top of it. Cost at rest: AA edges hard-cut and windows below
  // the cutoff drop out. alphaCutoff pinned: Qt's default moves the edge.
  property real faceOpacity: 1
  // Shared arc mesh or null = flat rectangle; Qt requires an
  // empty source with custom geometry, hence the switch.
  property Geometry cylinderMesh: null
  // NoCulling always (inner wall); Cube.faceCullMode is the single
  // source. Overlap is paint order, not culling.
  property int cullMode: Material.NoCulling
  // Window layers, resolved in Cube: LOD decision, step request,
  // plate alpha; budget = fixed cap in layerGeometry.js. layersActive
  // false = zero nodes, empty layeredIds (renders nothing).
  property bool layersActive: false
  property real layerGap: 30
  property real layerPlateOpacity: 0
  // Shadow band (0-120 px), clamped by Cube: the capture crop reads it.
  property real layerShadow: 0
  // Calibration seam: null at runtime; a test stub injects a contentRect.
  property var layerBboxProbe: null
  // Pile opacity (rotation key while turning, 1 at rest), animated in
  // ScreenView. The face material NEVER reads it: face rendering stays
  // independent of the layer machinery.
  property real layerOpacity: 1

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
    windowModel: faceRoot.windowModel
    active: faceRoot.layersActive
    layerGap: faceRoot.layerGap
    plateOpacity: faceRoot.layerPlateOpacity
    layerOpacity: faceRoot.layerOpacity
    layerShadow: faceRoot.layerShadow
    bboxProbe: faceRoot.layerBboxProbe
  }

  // --- mirror feed --------------------------------------------------
  // FloorMirror reuses the SAME grab Texture (one capture, two consumers) and
  // the face's own placement/scale/mesh: the reflection is the real geometry
  // flipped about the floor plane, exact at any camera angle.
  readonly property alias mirrorTexture: faceGrabTexture
  readonly property vector3d mirrorModelScale: face.scale
  readonly property string mirrorModelSource: face.source
  readonly property Geometry mirrorModelGeometry: face.geometry

  // --- live-state accessors ---
  readonly property QtObject windowLayers: faceLayers
}
