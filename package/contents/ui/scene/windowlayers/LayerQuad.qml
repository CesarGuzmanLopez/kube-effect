/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry

// qmllint: face is CubeFace and win a KWin Window at runtime; the QObject
// base types and the qmltypes-less KWin module hide those members.
// qmllint disable missing-property incompatible-type

// One layered window of a face, pushed outwards by its stacking rank. With
// WindowLayerDeform off (or on a flat face) it is the "#Rectangle" quad on
// the plane tangent to the face centre (+z normal). ON, the window BECOMES the
// surface: a subdivided patch on the lune or the arc (radial normals, so the
// content bends with the face) and two flat halves on a star panel, one per
// panel side (LayerQuadMesh). One material carries one WindowThumbnail
// capture.
Model {
  id: quad

  required property var model
  required property int index
  // The WindowLayers root: rank map, resolved numbers, opacity.
  required property QtObject face

  readonly property QtObject win: model.window !== null && model.window !== undefined ? model.window : null
  // Item centre in face-local px (Y flipped like the grab), from the single
  // row-centre formula (face.rowCenterX/Y).
  readonly property real localX: face.rowCenterX(win)
  readonly property real localY: face.rowCenterY(win)
  // Surface mode, resolved by Cube from the ACTIVE meshes; deform OFF keeps
  // every quad on the tangent plane even on a curved face.
  readonly property bool deformOn: face.deform === true
  // Globe lune: the quad centre on the ball (sphere centre at (0, 0, -R) in
  // the face frame) plus the outward normal there; null on the tangent plane.
  // The flat quad reads the point, the bent patch only the normal (ladder).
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
  // Bent patch on any curved/folded face: the mesh holder builds the surface
  // patch (lune, arc) or the two flat star halves, all with window-relative
  // UVs. A failed holder (Helpers missing) falls back to the flat tangent
  // quad, which on the ball/drum still rides the surface at its centre, so
  // the released grab hole always has a window in it.
  property bool bendFailed: false
  readonly property bool bent: !quad.bendFailed && deformOn && (face.surface === "sphere" && face.sphereRadius > 0 && face.bandHalfSpan > 0 || face.surface === "cylinder" && face.cylinderRadius > 0 || face.surface === "star" && face.starAngle > 0)
  // Classic look (deform off, or a flat face): the row centre on the plane
  // tangent to the face centre, +Z normal. Read only by the flat branch.
  readonly property var tangentPose: LayerGeometry.planeLayerPlacement(quad.localX, quad.localY)
  // Face-local centre: flat = row centre; sphere/drum = the surface point
  // pushed out by the SAME rank depth along the normal (the ladder follows
  // the curve); bent = the patch already lives in face px, so only the rank
  // depth along the SAME outward normal (radial on the ball/drum, +Z on the
  // star): one shared direction per quad, so layers sort and never cross.
  readonly property real placeX: quad.spherePose !== null ? quad.spherePose.position.x + quad.spherePose.normal.x * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.position.x + quad.arcPose.normal.x * quad.layerDepthOut : quad.tangentPose.position.x
  readonly property real placeY: quad.spherePose !== null ? quad.spherePose.position.y + quad.spherePose.normal.y * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.position.y + quad.arcPose.normal.y * quad.layerDepthOut : quad.tangentPose.position.y
  readonly property real placeZ: quad.spherePose !== null ? quad.spherePose.position.z + quad.spherePose.normal.z * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.position.z + quad.arcPose.normal.z * quad.layerDepthOut : quad.layerDepthOut
  // Bent ladder: the patch carries the surface point itself, so the Model
  // holds only the rank depth along the outward normal at the window centre.
  readonly property real offsetX: quad.spherePose !== null ? quad.spherePose.normal.x * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.normal.x * quad.layerDepthOut : 0
  readonly property real offsetY: quad.spherePose !== null ? quad.spherePose.normal.y * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.normal.y * quad.layerDepthOut : 0
  readonly property real offsetZ: quad.spherePose !== null ? quad.spherePose.normal.z * quad.layerDepthOut : quad.arcPose !== null ? quad.arcPose.normal.z * quad.layerDepthOut : quad.layerDepthOut
  // Pure provenance (geometry never branches on it): usable frameGeometry?
  readonly property bool framePropAgrees: win !== null && win.frameGeometry !== undefined && win.frameGeometry !== null && win.frameGeometry.width > 0 && win.frameGeometry.height > 0
  readonly property string frameSource: framePropAgrees ? "frameGeometry" : "grab"
  // Raw stacking order; row index is only the tie-breaker without the property.
  readonly property int order: win !== null && win.stackingOrder !== undefined && win.stackingOrder !== null ? win.stackingOrder : index
  // Discards live in layerGeometry.layerVisible: dropped rows
  // stay flat in the grab. Safe side: fewer holes, never a hole without a quad.
  readonly property bool showLayer: LayerGeometry.layerVisible(win)
  // Guard-read on revision (maxRank pattern): re-evaluates when the rank map
  // changes, keeping step and depth in sync across quads.
  readonly property real layerDepthOut: face.revision >= 0 ? LayerGeometry.layerDepthOut(face.rankOf(quad.trackedId), face.fittedGap) : LayerGeometry.LAYER_EPSILON
  // Calibration seam state: pending -> flat; measured ->
  // crop follows the seam rect; full (frameless/maximized) -> identity;
  // failed -> flat, flagged.
  property var bbox: null
  property bool bboxFailed: false
  property int measureCalls: 0
  // Frame extent per dimension: usable frameGeometry value, else the row size
  // (frame=grab fallback -> extra 0 -> identity).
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
  // The band only applies where a shadow EXISTS: maximized/fullscreen/borderless
  // windows have none, and cropping would cut real content.
  readonly property real shadowBand: win !== null && (win.maximizeMode > 0 || win.fullScreen === true || win.noBorder === true) ? 0 : face.shadowResolved
  // Thumbnail item explicit vs implicit size: the HUD prints both.
  readonly property size itemSize: Qt.size(thumbItem.width, thumbItem.height)
  readonly property size implicitSize: Qt.size(thumbItem.implicitWidth, thumbItem.implicitHeight)
  readonly property var formulaBox: win !== null && win.width > 0 && win.height > 0 ? LayerGeometry.visibleSubRect(win.width, win.height, quad.fgW, quad.fgH) : null
  readonly property bool seamActive: face.bboxProbe !== null && face.bboxProbe !== undefined
  readonly property bool bboxMeasured: bbox !== null && bbox !== undefined && !bboxFailed
  // The rect driving the capture crop: seam measurement when a probe is wired,
  // the formula otherwise (runtime: always), inset by the shadow band so the
  // crop lands on the visible body.
  readonly property var calibBox: LayerGeometry.insetShadow(seamActive ? (bboxMeasured ? bbox : null) : formulaBox, quad.shadowBand)
  readonly property bool calibrated: calibBox !== null && calibBox !== undefined
  readonly property bool bboxFull: calibrated && win !== null && LayerGeometry.bboxIsFull(calibBox, win.width, win.height)
  readonly property string bboxState: seamActive ? (bboxFailed ? "failed" : bboxMeasured ? (bboxFull ? "full" : "measured") : showLayer ? "pending" : "off") : calibrated ? (bboxFull ? "off-full" : "off") : "idle"
  // The crop in Texture coordinates: identity while full, null while the rect
  // cannot be resolved (the Texture keeps the full item).
  readonly property var texUv: quad.calibrated && !quad.bboxFull && win !== null ? LayerGeometry.bboxToUv(quad.calibBox, win.width, win.height) : null
  readonly property bool cropped: quad.texUv !== null && quad.texUv !== undefined
  // Pinned while the window still exists: the flush keys the face map by it
  // and the depth binding reads it.
  property var trackedId: null
  // Face desktop re-exposed for picking: a click on a quad selects its
  // face's desktop.
  readonly property QtObject desktop: face.desktop

  // immediate: on activation the id must reach the face's map before the
  // first paint, else the window shows flat and then jumps onto the ladder.
  // Stacking changes keep the coalesced (deferred) refresh.
  function syncOrder(immediate) {
    // Pin the id while the window still exists; the face derives its map
    // from the live delegates at flush (no incremental note/forget).
    if (quad.win !== null) {
      quad.trackedId = quad.win.internalId;
    }
    if (immediate === true) {
      face.flushOrderRefresh();
      return;
    }
    face.scheduleOrderRefresh();
  }

  // Only the seam feeds measurements; without a probe
  // this does nothing (zero grabs at runtime).
  function scheduleMeasure() {
    if (face.bboxProbe === null || face.bboxProbe === undefined) {
      return;
    }
    if (!quad.showLayer) {
      return;
    }
    measure();
  }

  // undefined = "not measured yet"; null/degenerate rect = failed calibration
  // (flat fallback, flagged, never silent).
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
    quad.measureCalls += 1;
    applyBox(face.bboxProbe(quad));
  }

  // Hand-off gate: a quad paints only after the face grab released its wId;
  // both sides read the same map, so a window is never drawn twice (flat in
  // the grab and as a quad) in one frame.
  readonly property bool released: quad.trackedId !== null && quad.trackedId !== undefined && quad.face.layeredIds[quad.trackedId] === true
  // A bent quad paints only once its patch exists (Helpers Loader Ready): a
  // model with no geometry would draw nothing anyway and log per frame.
  visible: quad.showLayer && quad.released && (!quad.bent || quad.geometry !== null)
  pickable: true
  castsShadows: false
  receivesShadows: false
  // Flat/tangent: the built-in #Rectangle primitive. Bent: the custom patch
  // (Qt wants source "" with custom geometry), still one capture per layer.
  source: quad.bent ? "" : "#Rectangle"
  geometry: quad.bent && bendLoader.item !== null ? bendLoader.item.mesh : null
  // Mirror feed: the floor copies this geometry instead of a rectangle when
  // the quad is bent.
  readonly property string mirrorSource: quad.bent ? "" : "#Rectangle"
  readonly property var mirrorGeometry: quad.bent ? quad.geometry : null
  scale: quad.bent ? Qt.vector3d(1, 1, 1) : Qt.vector3d(win !== null && win.width > 0 ? win.width / 100 : 1, win !== null && win.height > 0 ? win.height / 100 : 1, 1)
  // Flat: the row centre (on the ball/arc when deformed). Bent: only the
  // ladder offset, the patch carries its own px.
  position: Qt.vector3d(quad.bent ? quad.offsetX : quad.placeX, quad.bent ? quad.offsetY : quad.placeY, quad.bent ? quad.offsetZ : quad.placeZ)
  // Tangent plane: identity. Globe: YXZ pitch(-lat) then yaw(lon). Drum:
  // yaw(phi), so +Z is the radial normal. Bent: identity (geometry in px).
  eulerRotation: quad.bent ? Qt.vector3d(0, 0, 0) : quad.spherePose !== null ? Qt.vector3d(-quad.spherePose.latitude * 180 / Math.PI, quad.spherePose.azimuth * 180 / Math.PI, 0) : quad.arcPose !== null ? Qt.vector3d(0, quad.arcPose.azimuth * 180 / Math.PI, 0) : Qt.vector3d(0, 0, 0)

  // Bent window patch (lune / arc / star halves): one ProceduralMesh per
  // window. Helpers live ONLY in LayerQuadMesh.qml behind this Loader, so a
  // missing module fails this Loader alone and every layer falls back to its
  // flat quad (one journal line per face). Rows that never paint (docks,
  // minimized, empty) build no patch.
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
  // The ONE material: unlit capture, two-sided (a flat quad seen from behind
  // is the same window), crop from the shadow-band rect.
  property PrincipledMaterial frontMat: PrincipledMaterial {
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    // threshold over LAYER opacity: >= 0.99 Mask (depth writes settle
    // overlap), below Blend with the fade. Applies always (oblique overlap).
    alphaMode: quad.face.layerOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    // Pinned explicitly: never rely on a Qt default moving the edge.
    alphaCutoff: 0.5
    opacity: quad.face.layerOpacity
    baseColorMap: Texture {
      // Crop (formula rect minus the shadow band) normalised to the Texture
      // transform; identity while pending/failed/full. bboxToUv flips V
      // (origin bottom-left).
      positionU: quad.cropped ? quad.texUv.u0 : 0
      scaleU: quad.cropped ? quad.texUv.su : 1
      positionV: quad.cropped ? quad.texUv.v0 : 0
      scaleV: quad.cropped ? quad.texUv.sv : 1
      // ONE WindowThumbnail per layer.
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
    // No onFrameGeometryChanged handler needed: every resize that matters
    // reaches the capture item anyway (width/height follow the row).
  }

  // Resize re-arms the calibration seam (runtime no-op: formula path is pure
  // binding, no imperative state).
  Connections {
    target: thumbItem

    function onWidthChanged() {
      quad.scheduleMeasure();
    }

    function onHeightChanged() {
      quad.scheduleMeasure();
    }
  }

  // A recycled row points at a different window: re-pin the id and mark the
  // face dirty; the flush derives the map from the live delegates (no ghost
  // hole, no double paint, no stolen entry).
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
    // The face may already be tearing down; its map dies with it anyway.
    if (quad.face !== null && quad.face !== undefined) {
      quad.face.scheduleOrderRefresh();
    }
  }
}
