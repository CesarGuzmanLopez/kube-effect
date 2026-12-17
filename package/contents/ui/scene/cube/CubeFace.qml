/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry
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
  // Desktop label (DesktopLabels, resolved in ScreenCube/Cube): text and
  // switch arrive from the Cube delegate.
  property bool showLabel: false
  property string labelText: ""
  // Label LOD alpha multiplier (lod.js labelAlphaFor; 1 at the resting view).
  property real labelOpacity: 1
  // Desktop label placement/size/opacity (resolved in ScreenCube/Cube).
  property int labelPosition: 0
  property real labelSizePercent: 100
  property real labelOpacityPercent: 100
  // ReflectHull: faint environment sheen from the scene light probe; off
  // keeps the exact NoLighting material.
  property bool reflectHull: false
  // Shared curved mesh (drum arc, globe patch or star panel) or null = flat
  // rectangle; Qt wants an empty source with custom geometry.
  property Geometry curvedMesh: null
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
  property real layerGap: LayerGeometry.GAP_DEFAULT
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
  // WindowWobble: per-face gate and shared clock, forwarded to WindowLayers.
  property bool wobbleActive: false
  property real wobbleTime: 0
  // Open/close Burn transition: effective mode and progress from Cube.
  property int transitionMode: Constants.Transition.None
  property real transitionProgress: 1
  // Drag-and-drop hover highlight (WindowDragMove): multiplies the grab with
  // a cool tint while the pointer is over this desktop's face.
  property bool dropHighlight: false
  // Expo focus highlight (keyboard/pointer focus in the grid): warm amber tint
  // so the focused face is distinguishable from the cool DnD target. The DnD
  // target has priority when both apply.
  property bool expoFocus: false
  // Burn material failed to come up: Cube reports it to ScreenView, which
  // falls back to the Glide transition.
  property bool burnFailed: false
  signal burnUnavailable(string reason)
  readonly property bool burnActive: faceRoot.transitionMode === Constants.Transition.Burn && faceRoot.transitionProgress < 0.999
  // BurnMaterial is created only while Burn actually runs, never at rest and
  // never with another transition mode (zero shader/material cost then).
  property BurnMaterial burnMat: null
  readonly property bool burnMaterialReady: faceRoot.burnMat !== null && faceRoot.burnMat !== undefined && !faceRoot.burnFailed
  function noteBurnFailure(reason) {
    if (faceRoot.burnFailed) {
      return;
    }
    faceRoot.burnFailed = true;
    faceRoot.burnUnavailable(typeof reason === "string" && reason.length > 0 ? reason : "burn material unavailable");
    Qt.callLater(() => faceRoot.destroyBurnMaterial());
  }
  function syncBurnMaterial() {
    if (!faceRoot.burnActive) {
      faceRoot.destroyBurnMaterial();
      return;
    }
    if (faceRoot.burnMat !== null || faceRoot.burnFailed) {
      return;
    }
    try {
      const created = burnComponent.createObject(faceRoot);
      if (created === null || created === undefined) {
        faceRoot.noteBurnFailure("burn material could not be created");
        return;
      }
      if (faceRoot.burnFailed) {
        created.destroy();
        return;
      }
      faceRoot.burnMat = created;
    } catch (error) {
      faceRoot.noteBurnFailure("burn material could not be created");
    }
  }
  function destroyBurnMaterial() {
    if (faceRoot.burnMat === null) {
      return;
    }
    const old = faceRoot.burnMat;
    faceRoot.burnMat = null;
    old.destroy();
  }
  onBurnActiveChanged: faceRoot.syncBurnMaterial()
  onTransitionModeChanged: {
    if (faceRoot.transitionMode !== Constants.Transition.Burn) {
      faceRoot.burnFailed = false;
    }
  }
  Component.onCompleted: faceRoot.syncBurnMaterial()

  // Face grab of the desktop minus the layered windows (wId = "" marks
  // holes). pickable + desktop on the hit Model for ScreenView's click.
  Model {
    id: face

    // Re-exposed for picking (the root Node receives the role injection).
    property QtObject desktop: faceRoot.desktop

    scale: faceRoot.faceScale
    pickable: true
    source: faceRoot.curvedMesh === null ? "#Rectangle" : ""
    geometry: faceRoot.curvedMesh
    materials: [faceRoot.burnActive && faceRoot.burnMaterialReady ? faceRoot.burnMat : faceRoot.faceMat]
  }

  // Normal face material: used whenever Burn is not running (ReflectHull,
  // opacity Mask/Blend and alphaCutoff pinned).
  property PrincipledMaterial faceMat: PrincipledMaterial {
    cullMode: faceRoot.cullMode
    // ReflectHull on: fake environment reflection (no RTT) through the
    // SceneEnvironment light probe; off keeps NoLighting and the exact
    // current render.
    lighting: faceRoot.reflectHull ? PrincipledMaterial.FragmentLighting : PrincipledMaterial.NoLighting
    metalness: faceRoot.reflectHull ? 0.08 : 0.0
    roughness: faceRoot.reflectHull ? 0.35 : 0.5
    alphaMode: faceRoot.faceOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    alphaCutoff: 0.5
    opacity: faceRoot.faceOpacity
    // Priority: DnD target (cool blue), then expo focus (warm amber), else
    // the untouched white face colour.
    baseColor: faceRoot.dropHighlight ? Qt.rgba(0.62, 0.86, 1.0, 1.0) : faceRoot.expoFocus ? Qt.rgba(1.0, 0.78, 0.35, 1.0) : "#ffffff"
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

  // Burn material template: procedural noise dissolve over the same grab
  // texture, instantiated only while the Burn transition runs; the normal
  // material returns at progress 1. Shares the single face capture.
  Component {
    id: burnComponent
    BurnMaterial {
      captureTexture: faceGrabTexture
      burnProgress: faceRoot.transitionProgress
      materialOpacity: faceRoot.faceOpacity
      masked: faceRoot.faceOpacity < 0.99 ? 0 : 1
      alphaCutoff: 0.5
      faceCullMode: faceRoot.cullMode
    }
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
    wobbleActive: faceRoot.wobbleActive
    wobbleTime: faceRoot.wobbleTime
  }

  FaceLabel {
    visible: faceRoot.showLabel && !faceRoot.burnActive && faceRoot.labelText.length > 0 && faceRoot.faceOpacity * faceRoot.labelOpacity > 0.011
    text: faceRoot.labelText
    faceSize: faceRoot.faceSize
    faceOpacity: faceRoot.faceOpacity
    labelOpacity: faceRoot.labelOpacity
    labelPosition: faceRoot.labelPosition
    sizePercent: faceRoot.labelSizePercent
    opacityPercent: faceRoot.labelOpacityPercent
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
