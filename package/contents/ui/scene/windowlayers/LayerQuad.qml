/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry

// qmllint: face is CubeFace and win a KWin Window at runtime; the QObject
// base types and the qmltypes-less KWin module hide those members.
// qmllint disable missing-property incompatible-type

// One layered window of a face, pushed outwards by its stacking rank. Deform
// off (or a flat face): the "#Rectangle" quad on the plane tangent to the
// face centre. Deform on: a subdivided patch on the lune or the arc (radial
// normals, the content bends with the face) and two flat halves split at the
// crease on a star panel (LayerQuadMesh). One material, one WindowThumbnail
// capture.
Model {
  id: quad

  required property var model
  required property int index
  // The WindowLayers root: rank map, resolved numbers, opacity.
  required property QtObject face

  readonly property QtObject win: model.window !== null && model.window !== undefined ? model.window : null
  // Item centre in face-local px (Y flipped like the grab), from
  // face.rowCenterX/Y.
  readonly property real localX: face.rowCenterX(win)
  readonly property real localY: face.rowCenterY(win)
  readonly property bool deformOn: face.deform === true
  // Globe: centre on the ball (sphere centre at (0, 0, -R) in the face frame)
  // and the outward normal; null on the tangent plane. The flat quad reads the
  // point, the bent patch only the normal.
  readonly property bool onSphere: deformOn && face.surface === "sphere" && face.sphereRadius > 0
  readonly property var spherePose: {
    if (!quad.onSphere) {
      return null;
    }
    return LayerGeometry.globeLayerPlacement(quad.localX, quad.localY, face.faceSize.width, face.faceSize.height, face.sphereRadius, face.bandHalfSpan, face.faceGap);
  }
  // Drum: phi = x/R on the arc, radial normal; null on the tangent plane.
  readonly property bool onArc: deformOn && face.surface === "cylinder" && face.cylinderRadius > 0
  readonly property var arcPose: {
    if (!quad.onArc) {
      return null;
    }
    return LayerGeometry.cylinderLayerPlacement(quad.localX, quad.localY, face.cylinderRadius);
  }
  property bool bendFailed: false
  // Bent patch on a curved or folded face (lune, arc, star halves), with
  // window-relative UVs.
  readonly property bool bent: !quad.bendFailed && deformOn && (face.surface === "sphere" && face.sphereRadius > 0 && face.bandHalfSpan > 0 || face.surface === "cylinder" && face.cylinderRadius > 0 || face.surface === "star" && face.starAngle > 0)
  // Flat branch: the row centre on the plane tangent to the face centre, +Z
  // normal.
  readonly property var tangentPose: LayerGeometry.planeLayerPlacement(quad.localX, quad.localY)
  // Flat-quad centre in face px: the row centre, or the surface point pushed
  // out by the rank depth along the normal (the ladder follows the curve);
  // every layer shares that normal, so layers never cross. Bent quads use the
  // offsets below.
  readonly property real placeX: quad.spherePose !== null ? quad.spherePose.position.x + quad.spherePose.normal.x * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.position.x + quad.arcPose.normal.x * quad.layerDepthOut : quad.tangentPose.position.x
  readonly property real placeY: quad.spherePose !== null ? quad.spherePose.position.y + quad.spherePose.normal.y * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.position.y + quad.arcPose.normal.y * quad.layerDepthOut : quad.tangentPose.position.y
  readonly property real placeZ: quad.spherePose !== null ? quad.spherePose.position.z + quad.spherePose.normal.z * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.position.z + quad.arcPose.normal.z * quad.layerDepthOut : quad.layerDepthOut
  // Bent ladder: the patch carries the surface point, so the Model holds only
  // the rank depth along the outward normal at the window centre.
  readonly property real offsetX: quad.spherePose !== null ? quad.spherePose.normal.x * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.normal.x * quad.layerDepthOut : 0
  readonly property real offsetY: quad.spherePose !== null ? quad.spherePose.normal.y * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.normal.y * quad.layerDepthOut : 0
  readonly property real offsetZ: quad.spherePose !== null ? quad.spherePose.normal.z * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.normal.z * quad.layerDepthOut : quad.layerDepthOut
  // HUD provenance: frameGeometry when usable, else the grab.
  readonly property bool framePropAgrees: win !== null && win.frameGeometry !== undefined && win.frameGeometry !== null && win.frameGeometry.width > 0 && win.frameGeometry.height > 0
  readonly property string frameSource: framePropAgrees ? "frameGeometry" : "grab"
  // Raw stacking order; row index is only the tie-breaker without the property.
  readonly property int order: win !== null && win.stackingOrder !== undefined && win.stackingOrder !== null ? win.stackingOrder : index
  // Drops live in layerGeometry.layerVisible; dropped rows stay flat in the
  // grab (fewer holes, never a hole without a quad).
  readonly property bool showLayer: LayerGeometry.layerVisible(win)
  // Rank step; the revision read re-evaluates it when the rank map changes.
  readonly property real layerDepthOut: face.revision >= 0 ? LayerGeometry.layerDepthOut(face.rankOf(quad.trackedId), face.fittedGap) : LayerGeometry.LAYER_EPSILON
  // Calibration seam state: pending -> flat; measured -> crop follows the
  // seam rect; full (frameless/maximized) -> identity; failed -> flat,
  // flagged.
  property var bbox: null
  property bool bboxFailed: false
  // Frame extent: the usable frameGeometry value, else the row size.
  function frameDim(dim) {
    if (quad.win === null) {
      return 0;
    }
    const fg = quad.win.frameGeometry;
    const v = fg !== undefined && fg !== null ? fg[dim] : undefined;
    return v > 0 ? v : quad.win[dim];
  }
  readonly property real fgW: quad.frameDim("width")
  readonly property real fgH: quad.frameDim("height")
  // Thumbnail item explicit vs implicit size: the HUD prints both.
  readonly property size itemSize: Qt.size(thumbItem.width, thumbItem.height)
  readonly property size implicitSize: Qt.size(thumbItem.implicitWidth, thumbItem.implicitHeight)
  readonly property var formulaBox: win !== null && win.width > 0 && win.height > 0 ? LayerGeometry.visibleSubRect(win.width, win.height, quad.fgW, quad.fgH) : null
  readonly property bool seamActive: face.bboxProbe !== null && face.bboxProbe !== undefined
  readonly property bool bboxMeasured: bbox !== null && bbox !== undefined && !bboxFailed
  // Rect driving the capture crop: the seam measurement when a probe is
  // wired, the formula otherwise, so the crop lands on the visible body.
  readonly property var calibBox: seamActive ? (bboxMeasured ? bbox : null) : formulaBox
  readonly property bool calibrated: calibBox !== null && calibBox !== undefined
  readonly property bool bboxFull: calibrated && win !== null && LayerGeometry.bboxIsFull(calibBox, win.width, win.height)
  readonly property string bboxState: seamActive ? (bboxFailed ? "failed" : bboxMeasured ? (bboxFull ? "full" : "measured") : showLayer ? "pending" : "off") : calibrated ? (bboxFull ? "off-full" : "off") : "idle"
  // Crop in Texture coordinates: null while full or unresolved (the Texture
  // keeps the full item).
  readonly property var texUv: quad.calibrated && !quad.bboxFull && win !== null ? LayerGeometry.bboxToUv(quad.calibBox, win.width, win.height) : null
  readonly property bool cropped: quad.texUv !== null && quad.texUv !== undefined
  // Pinned while the window lives: the face map is keyed by it and the depth
  // binding reads it.
  property var trackedId: null
  // Face desktop re-exposed for picking: a click on a quad selects its
  // face's desktop.
  readonly property QtObject desktop: face.desktop

  // immediate: on activation the id must reach the face map before the first
  // paint, else the window jumps from flat to the ladder. Stacking changes
  // keep the deferred refresh.
  function syncOrder(immediate) {
    // Pin the id while the window exists; the face derives its map from the
    // live delegates at flush.
    if (quad.win !== null) {
      quad.trackedId = quad.win.internalId;
    }
    if (immediate === true) {
      face.flushOrderRefresh();
      return;
    }
    face.scheduleOrderRefresh();
  }

  // Only the seam measures; without a probe this does nothing.
  function scheduleMeasure() {
    if (face.bboxProbe === null || face.bboxProbe === undefined) {
      return;
    }
    if (!quad.showLayer) {
      return;
    }
    measure();
  }

  // undefined = not measured yet; null or degenerate rect = failed
  // calibration (flat fallback, flagged).
  function applyBox(box) {
    if (box === undefined) {
      return;
    }
    if (box === null || !(box.w > 0) || !(box.h > 0) || !(box.x >= 0) || !(box.y >= 0)) {
      quad.bboxFailed = true;
      return;
    }
    quad.bboxFailed = false;
    quad.bbox = {
      x: box.x,
      y: box.y,
      w: box.w,
      h: box.h
    };
  }

  function measure() {
    applyBox(face.bboxProbe(quad));
  }

  // Hand-off gate: the quad paints only after the grab released its wId, so a
  // window is never drawn twice in one frame.
  readonly property bool released: quad.trackedId !== null && quad.trackedId !== undefined && quad.face.layeredIds[quad.trackedId] === true
  // A bent quad needs its patch (Helpers Loader Ready): no geometry would
  // draw nothing.
  visible: quad.showLayer && quad.released && (!quad.bent || quad.geometry !== null)
  pickable: true
  castsShadows: false
  receivesShadows: false
  // Flat: the built-in #Rectangle. Bent: the custom patch (source "" with
  // custom geometry), still one capture per layer.
  source: quad.bent ? "" : "#Rectangle"
  geometry: quad.bent && bendLoader.item !== null ? bendLoader.item.mesh : null
  // Mirror feed: the floor copies the patch instead of a rectangle.
  readonly property string mirrorSource: quad.bent ? "" : "#Rectangle"
  readonly property var mirrorGeometry: quad.bent ? quad.geometry : null
  scale: quad.bent ? Qt.vector3d(1, 1, 1) : Qt.vector3d(win !== null && win.width > 0 ? win.width / 100 : 1, win !== null && win.height > 0 ? win.height / 100 : 1, 1)
  // Flat: the row centre (on the ball/arc when deformed). Bent: only the
  // ladder offset, since the patch carries its own px.
  position: Qt.vector3d(quad.bent ? quad.offsetX : quad.placeX, quad.bent ? quad.offsetY : quad.placeY, quad.bent ? quad.offsetZ : quad.placeZ)
  // Tangent plane: identity. Globe: YXZ pitch(-lat) then yaw(lon). Drum:
  // yaw(phi), so +Z is the radial normal. Bent: identity (geometry in px).
  eulerRotation: quad.bent ? Qt.vector3d(0, 0, 0) : quad.spherePose !== null ? Qt.vector3d(-quad.spherePose.latitude * 180 / Math.PI, quad.spherePose.azimuth * 180 / Math.PI, 0) : quad.arcPose !== null ? Qt.vector3d(0, quad.arcPose.azimuth * 180 / Math.PI, 0) : Qt.vector3d(0, 0, 0)

  // Bent patch (lune / arc / star halves), one ProceduralMesh per window.
  // Helpers live only in LayerQuadMesh.qml, so a missing module fails this
  // Loader alone and every layer falls back to the flat quad (one journal line
  // per face). Rows that never paint (docks, minimized, empty) build no patch.
  Loader {
    id: bendLoader
    active: quad.bent && quad.showLayer
    source: "LayerQuadMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error) {
        quad.bendFailed = true;
        if (!quad.face.bendWarned) {
          quad.face.bendWarned = true;
          console.warn("kube-effect: window layer mesh unavailable (QtQuick3D.Helpers missing?); layered windows fall back to the flat quad");
        }
      }
    }
    onLoaded: {
      item.faceX = Qt.binding(() => quad.localX);
      item.faceY = Qt.binding(() => quad.localY);
      item.windowWidth = Qt.binding(() => quad.win !== null && quad.win.width > 0 ? quad.win.width : 0);
      item.windowHeight = Qt.binding(() => quad.win !== null && quad.win.height > 0 ? quad.win.height : 0);
      item.faceWidth = Qt.binding(() => quad.face.faceSize.width);
      item.faceHeight = Qt.binding(() => quad.face.faceSize.height);
      item.pointPanels = Qt.binding(() => quad.face.starPoint === true);
      item.angleDegrees = Qt.binding(() => quad.face.starAngle);
      item.surface = Qt.binding(() => quad.face.surface);
      item.radius = Qt.binding(() => quad.face.surface === "sphere" ? quad.face.sphereRadius : quad.face.cylinderRadius);
      item.bandHalfSpan = Qt.binding(() => quad.face.bandHalfSpan);
      item.faceGap = Qt.binding(() => quad.face.faceGap);
    }
  }
  // One material: unlit capture, two-sided (a flat quad from behind is the
  // same window), cropped to the visible body.
  property PrincipledMaterial frontMat: PrincipledMaterial {
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    // Mask at layerOpacity >= 0.99 (depth writes settle the overlap), below
    // that Blend with the fade.
    alphaMode: quad.face.layerOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    // Pinned explicitly: never rely on a Qt default moving the edge.
    alphaCutoff: 0.5
    opacity: quad.face.layerOpacity
    baseColorMap: Texture {
      // Crop normalised to the Texture transform (identity while
      // pending/failed/full); bboxToUv flips V for the bottom-left origin.
      positionU: quad.cropped ? quad.texUv.u0 : 0
      scaleU: quad.cropped ? quad.texUv.su : 1
      positionV: quad.cropped ? quad.texUv.v0 : 0
      scaleV: quad.cropped ? quad.texUv.sv : 1
      // One WindowThumbnail per layer.
      sourceItem: KWinComponents.WindowThumbnail {
        id: thumbItem
        wId: quad.showLayer && quad.win !== null ? quad.win.internalId : ""
        width: quad.win !== null && quad.win.width > 0 ? quad.win.width : 1
        height: quad.win !== null && quad.win.height > 0 ? quad.win.height : 1
      }
    }
  }
  materials: [quad.frontMat]

  Connections {
    target: quad.win

    function onStackingOrderChanged() {
      quad.syncOrder();
    }
    // Every resize that matters reaches the capture item through width/height,
    // so frameGeometry needs no handler.
  }

  // Resize re-arms the seam; a no-op at runtime, where the formula path has no
  // state.
  Connections {
    target: thumbItem

    function onWidthChanged() {
      quad.scheduleMeasure();
    }

    function onHeightChanged() {
      quad.scheduleMeasure();
    }
  }

  // A recycled row points at another window: re-pin the id and mark the face
  // dirty.
  onWinChanged: quad.syncOrder()

  onShowLayerChanged: {
    quad.syncOrder();
    quad.scheduleMeasure();
  }

  Component.onCompleted: {
    quad.syncOrder(true);
    quad.scheduleMeasure();
  }
  Component.onDestruction: {
    // The face may already be tearing down; its map dies with it.
    if (quad.face !== null && quad.face !== undefined) {
      quad.face.scheduleOrderRefresh();
    }
  }
}
