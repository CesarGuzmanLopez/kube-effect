/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "layerGeometry.js" as LayerGeometry

// qmllint: face is CubeFace and win a KWin Window at runtime; the QObject
// base types and the qmltypes-less KWin module hide those members.
// qmllint disable missing-property incompatible-type

// ONE layered window of a face : a Model pushed OUTWARDS along the face
// normal by its stacking rank; the face grab releases exactly this window
// (wId = ""), leaving the hole. THE LADDER IS UNCONDITIONAL: position.z is always
// the rank depth (pending/failed render flat, strict monotonicity); only the
// box's half-thickness shifts it so the FRONT lands on the ladder.
// Front/back subsets share ONE textured material (one capture; mirror = static
// UVs + viewpoint); the sides subset is the Fragment-lit edge. Runtime NEVER
// calls grabToImage: bbox/measureCalls exist only for calibration
// seam; without a probe the runtime path leaves measureCalls == 0.
Model {
  id: quad

  required property var model
  required property int index
  // The WindowLayers root: rank map, resolved numbers, shared mesh, opacity.
  required property QtObject face

  readonly property QtObject win: model.window !== null && model.window !== undefined ? model.window : null
  // Item rect centre in face-local px (Y flipped like the grab): what the flat
  // quad and un-calibrated box cover. ONE row-centre formula (face.rowCenterX/Y).
  readonly property real localX: face.rowCenterX(win)
  readonly property real localY: face.rowCenterY(win)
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
  // The face's effective thickness; eff 0 is flat parity by definition.
  readonly property real slabEff: face.layerSlabEff
  // Calibration seam state: pending -> flat; measured ->
  // crop + box follow the seam rect; full (frameless/maximized) -> identity;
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
  // The box driving crop/rect: seam measurement when a probe is wired,
  // the formula otherwise (runtime: always).
  readonly property var calibBox: LayerGeometry.applyRimInset(seamActive ? (bboxMeasured ? bbox : null) : formulaBox, face.rimModeResolved, quad.shadowBand, face.rimPercentResolved)
  readonly property bool calibrated: calibBox !== null && calibBox !== undefined
  readonly property bool bboxFull: calibrated && win !== null && LayerGeometry.bboxIsFull(calibBox, win.width, win.height)
  readonly property string bboxState: seamActive ? (bboxFailed ? "failed" : bboxMeasured ? (bboxFull ? "full" : "measured") : slabEff > 0 ? (showLayer ? "pending" : "off") : "idle") : calibrated ? (bboxFull ? "off-full" : "off") : "idle"
  // SHAPE decision (box vs flat) reads calibration; DEPTH does not. showLayer in
  // the conjunction: hidden dropped rows never count as boxes.
  readonly property bool boxActive: face.slabBox !== null && face.slabBox !== undefined && quad.slabEff > 0 && quad.showLayer && quad.calibrated
  readonly property var texUv: quad.boxActive && !quad.bboxFull && win !== null ? LayerGeometry.bboxToUv(quad.calibBox, win.width, win.height) : null
  readonly property var boxRect: quad.boxActive && win !== null ? LayerGeometry.bboxSceneRect(quad.calibBox, localX, localY, win.width, win.height) : null
  // One source for the crop guards and the placed-box scale/position below.
  readonly property bool cropped: quad.texUv !== null && quad.texUv !== undefined
  readonly property var placedRect: quad.boxActive && quad.boxRect !== null ? quad.boxRect : null
  // Pinned while the window still exists: the flush keys the face map by it
  // and the depth binding reads it.
  property var trackedId: null
  // Face desktop re-exposed for picking: a click on a quad selects its
  // face's desktop.
  readonly property QtObject desktop: face.desktop

  function syncOrder() {
    // Pin the id while the window still exists; the face derives its map
    // from the live delegates at flush (no incremental note/forget).
    if (quad.win !== null) {
      quad.trackedId = quad.win.internalId;
    }
    face.scheduleOrderRefresh();
  }

  // Only the seam feeds measurements; without a probe
  // this does nothing (zero grabs at runtime).
  function scheduleMeasure() {
    if (face.bboxProbe === null || face.bboxProbe === undefined) {
      return;
    }
    if (quad.slabEff <= 0 || !quad.showLayer) {
      return;
    }
    measure();
  }

  // undefined = "not measured yet"; null/degenerate rect = failed calibration
  // (flat fallback, flagged — never silent).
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

  // Hand-off gate: a quad paints ONLY after the face grab released its wId.
  // Both sides read the same map (built in one call), so a window is never
  // drawn twice for a frame (flat in the grab AND as a box) at activation.
  readonly property bool released: quad.trackedId !== null && quad.trackedId !== undefined && quad.face.layeredIds[quad.trackedId] === true
  visible: quad.showLayer && quad.released
  pickable: true
  castsShadows: false
  receivesShadows: false
  // Shared unit box (Qt requires empty source with custom geometry), or the
  // exact flat built-in quad.
  source: quad.boxActive ? "" : "#Rectangle"
  geometry: quad.boxActive ? face.slabBox : null
  // Box spans the DERIVED body rect (face units) x EFFECTIVE thickness (unit
  // depth 100 -> scale eff/100); full bbox gives the item rect back. Flat
  // quad z scale stays 1.
  scale: Qt.vector3d(quad.placedRect !== null ? quad.placedRect.w / 100 : win !== null && win.width > 0 ? win.width / 100 : 1, quad.placedRect !== null ? quad.placedRect.h / 100 : win !== null && win.height > 0 ? win.height / 100 : 1, quad.boxActive ? face.slabDepth / 100 : 1)
  // x/y, source and crop are state-dependent; z is ALWAYS the ladder (the box's
  // half-thickness shift is its only state influence).
  position: Qt.vector3d(quad.placedRect !== null ? quad.placedRect.x : localX, quad.placedRect !== null ? quad.placedRect.y : localY, quad.boxActive ? layerDepthOut - face.slabDepth / 2 : layerDepthOut)
  // Front/back subsets share this ONE material (and its one Texture): one
  // capture per layer, never a second grab, never a coloured back (reads as a
  // dark slab).
  property PrincipledMaterial frontMat: PrincipledMaterial {
    lighting: PrincipledMaterial.NoLighting
    // CLOSED box must cull: NoCulling renders far inner walls over the near skin
    // through transparent pixels (black bezel). Flat quad stays two-sided.
    cullMode: quad.boxActive ? Material.BackFaceCulling : Material.NoCulling
    // threshold over LAYER opacity: >= 0.99 Mask (depth writes settle
    // overlap), below Blend with the fade. Applies always (oblique overlap).
    alphaMode: quad.face.layerOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    // Pinned explicitly: never rely on a Qt default moving the edge.
    alphaCutoff: 0.5
    opacity: quad.face.layerOpacity
    baseColorMap: Texture {
      // Crop (formula rect inset by rim px/%) normalised to the Texture
      // transform; identity (0/1) while pending/failed/full. bboxToUv
      // flips V (origin bottom-left).
      positionU: quad.cropped ? quad.texUv.u0 : 0
      scaleU: quad.cropped ? quad.texUv.su : 1
      positionV: quad.cropped ? quad.texUv.v0 : 0
      scaleV: quad.cropped ? quad.texUv.sv : 1
      // ONE WindowThumbnail per layer, shared by front and back subsets.
      sourceItem: KWinComponents.WindowThumbnail {
        id: thumbItem
        wId: quad.showLayer && quad.win !== null ? quad.win.internalId : ""
        width: quad.win !== null && quad.win.width > 0 ? quad.win.width : 1
        height: quad.win !== null && quad.win.height > 0 ? quad.win.height : 1
      }
    }
  }
  // Subset 2 (four SIDES): edge colour, FRAGMENT-lit (unlit flat colour reads as
  // a shadow, not a solid); roughness keeps it matte plastic. baseColor/metalness
  // are the PrincipledMaterial spellings (live loader rejects diffuseColor/
  // metallic). Flat layers bind no subset — materials list shape stays constant.
  property PrincipledMaterial edgeMat: PrincipledMaterial {
    lighting: PrincipledMaterial.FragmentLighting
    roughness: 0.7
    metalness: 0.0
    cullMode: Material.BackFaceCulling
    alphaMode: quad.face.layerOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    alphaCutoff: 0.5
    baseColor: quad.face.edgeColor
    opacity: quad.face.layerOpacity
  }
  // Subset order of SlabMesh.qml: 0 = front, 1 = BACK, 2 = sides.
  materials: [quad.frontMat, quad.frontMat, quad.edgeMat]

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
    quad.syncOrder();
    quad.scheduleMeasure();
  }
  Component.onDestruction: {
    // The face may already be tearing down; its map dies with it anyway.
    if (quad.face !== null && quad.face !== undefined) {
      quad.face.scheduleOrderRefresh();
    }
  }
}
