/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry

// Window layers of ONE face: quads pushed outwards by stacking rank, derived
// from the live delegates at each flush; the grab releases exactly
// layeredIds as holes and never shrinks. LayerQuad owns the geometry: the
// flat quad on the tangent plane at the face centre (WindowLayerDeform off)
// or the face surface itself (a bent patch on the ball and the drum, halves
// split at the crease on the star). The plate sits at z=-2 and is ALWAYS
// Blend; it only exists on a
// truly flat face (a flat rectangle would cut a curved or folded one), and
// quads/plate fade with layerOpacity, never face opacity.
//
// Qt trap: the id must not be "layers": Node has an int member "layers" and
// unqualified refs resolve members before ids, so id "layers" reads as 1.
Node {
  id: root

  // Desktop this face shows (WindowFilterModel input) + 2D identity turning
  // global window rects into face-local px (same screenGeometry the grab uses).
  required property QtObject desktop
  required property size faceSize
  // The pile lives on the face plane: quads, plate and their px offsets are
  // in face units, so no extra scale or depth offset is needed.
  property rect screenGeometry: Qt.rect(0, 0, faceSize.width, faceSize.height)
  property string screenName: ""
  // Shared global window list from Cube (via CubeFace); the filter reads it
  // instead of owning a per-face WindowModel.
  property var windowModel: null
  // Quad activation, resolved by Cube from WindowLayering + WindowLayerLodFaces
  // distance (false => zero nodes, visible effect).
  property bool active: false
  // Resolved by Cube via layerGeometry.js: requested step px (0-600) and plate
  // alpha (0-1). Budget is the fixed LAYER_DEPTH_CAP for every shape.
  property real layerGap: LayerGeometry.GAP_DEFAULT
  property real plateOpacity: LayerGeometry.PLATE_OPACITY_DEFAULT
  // Calibration seam; runtime always uses the formula (visibleSubRect):
  // grabToImage on a Texture.sourceItem never completes in KWin and disturbs
  // the shared texture, so no runtime path calls it.
  property var bboxProbe: null
  // Shadow band request, resolved to 0-120 px (0 = no crop change): the capture
  // carries the decoration's shadow INSIDE the thumbnail item, so the crop
  // starts at the visible body.
  property var layerShadow: LayerGeometry.SHADOW_DEFAULT
  readonly property real shadowResolved: LayerGeometry.shadowUnits(root.layerShadow)
  // Effective pile opacity (ScreenView animates): 1 at rest, rotation key while
  // turning. alphaMode reads THIS: >= 0.99 Mask (depth writes), below Blend.
  property real layerOpacity: 1
  // Surface placement, resolved by Cube from the ACTIVE meshes: "sphere",
  // "cylinder", "star" or "flat". deform OFF keeps every quad on the plane
  // tangent to the face centre; 0 radius/angle inputs degrade to that plane.
  property string surface: "flat"
  property bool deform: true
  property real sphereRadius: 0
  property real bandHalfSpan: 0
  property real faceGap: 0
  property real cylinderRadius: 0
  property bool starPoint: false
  property real starAngle: 0
  // Set once by the first bent quad whose patch holder cannot load (one
  // journal line per face; the quads themselves fall back to the flat quad).
  property bool bendWarned: false

  // internalId -> stackingOrder for this face only, derived from the live
  // quads on each flush (internalId is global and never recycled; rows are).
  property var orderById: ({})
  // Bumped once per coalesced refresh; depth bindings read it to re-evaluate
  // (ranks never depend on delegate completion order).
  property int revision: 0
  // Snapshot id -> true of windows with a quad: CubeFace feeds the face grab so
  // exactly these ids are released with wId = "".
  property var layeredIds: ({})
  // One pending refresh per event-loop cycle: a burst of syncOrder calls
  // (K quads completing) costs ONE map rebuild and ONE grab re-filter,
  // not K of each (the O(K^2) rank walk runs once per cycle).
  property bool orderRefreshPending: false

  // revision read registers the dependency (counts up only), so every binding
  // re-evaluates on each coalesced refresh.
  readonly property int maxRank: root.revision >= 0 ? Math.max(0, Object.keys(root.orderById).length - 1) : 0
  readonly property real fittedGap: LayerGeometry.fittedGap(root.layerGap, root.maxRank)

  function scheduleOrderRefresh() {
    if (root.orderRefreshPending) {
      return;
    }
    root.orderRefreshPending = true;
    // Qt.callLater guards the scope object: a face destroyed before the tick
    // skips the call (the map dies with the face).
    Qt.callLater(root.flushOrderRefresh);
  }

  function flushOrderRefresh() {
    root.orderRefreshPending = false;
    // Derive from the LIVE delegates: a recycled row can neither strand its
    // old id nor delete an entry another delegate already registered.
    const next = {};
    for (let i = 0; i < quads.count; ++i) {
      const q = root.quadRef(i);
      if (q !== null && q.showLayer && q.trackedId !== null && q.trackedId !== undefined) {
        next[q.trackedId] = q.order;
      }
    }
    root.orderById = next;
    root.revision += 1;
    root.refreshLayeredIds();
  }

  function refreshLayeredIds() {
    // Fresh object every time: new identity emits the change signal the face
    // grab binding listens to (in-place mutation would not).
    const next = {};
    for (const id in root.orderById) {
      next[id] = true;
    }
    root.layeredIds = next;
  }

  // Row centre in face px (Y flipped like the texture): ONE formula for the
  // quad and the HUD.
  function rowCenterX(w) {
    if (w === null || w === undefined) {
      return 0;
    }
    return w.x - root.screenGeometry.x + w.width / 2 - root.faceSize.width / 2;
  }

  function rowCenterY(w) {
    if (w === null || w === undefined) {
      return 0;
    }
    return root.faceSize.height / 2 - (w.y - root.screenGeometry.y + w.height / 2);
  }

  // rank = how many layered windows of this face stack BELOW the given id.
  function rankOf(id) {
    const mine = root.orderById[id];
    if (mine === undefined) {
      return 0;
    }
    let rank = 0;
    for (const other in root.orderById) {
      if (root.orderById[other] < mine) {
        rank += 1;
      }
    }
    return rank;
  }

  // Normalised delegate access: objectAt may yield null or undefined.
  function quadRef(i) {
    const quad = quads.objectAt(i);
    return quad === undefined ? null : quad;
  }

  // Live quad feed for the floor mirror (it copies each real quad's SHARED
  // material and local transform); quadCount reads quads.count so the
  // mirror's bindings re-resolve when the pile syncs.
  readonly property int quadCount: quads.count
  function quadAt(i) {
    return root.quadRef(i);
  }
  // Live plate feed for the floor mirror (the dark veil behind the grab
  // holes): the mirror copies its transform and SHARED Blend material.
  readonly property alias plateNode: plate

  // The one window source (same three filters as the grab: activity, desktop,
  // screen). Discards are per-delegate (showLayer): the grab keeps dropped rows.
  KWinComponents.WindowFilterModel {
    id: windowFilter
    activity: KWinComponents.Workspace.currentActivity // qmllint disable missing-property
    desktop: root.desktop
    screenName: root.screenName
    windowModel: root.windowModel
  }

  // Veil just behind the face plane (z=-2): covers the grab holes so the solid
  // interior never shows, strictly behind every quad (those start at +epsilon).
  // Blend ALWAYS (uniform veil, nothing to depth-order); fades with the pile.
  // TRULY FLAT faces only: a flat rectangle would cut a lune, the drum's arc
  // or a folded star panel, so those faces keep their grab holes bare (the
  // interior shows through them) with deform on or off.
  Model {
    id: plate
    visible: root.active && root.surface === "flat" && root.plateOpacity > 0.001
    source: "#Rectangle"
    position: Qt.vector3d(0, 0, -LayerGeometry.plateDepth())
    scale: Qt.vector3d(root.faceSize.width / 100, root.faceSize.height / 100, 1)
    castsShadows: false
    receivesShadows: false
    materials: [
      PrincipledMaterial {
        lighting: PrincipledMaterial.NoLighting
        cullMode: Material.NoCulling
        alphaMode: PrincipledMaterial.Blend
        baseColor: LayerGeometry.PLATE_COLOR
        opacity: root.plateOpacity * root.layerOpacity
      }
    ]
  }

  // model 0 while the face does not layer (flag off / outside LOD): zero
  // quads and captures, empty layeredIds, the grab re-attaches every window.
  // qmllint disable unqualified
  Repeater3D {
    id: quads
    model: root.active ? windowFilter : 0
    delegate: LayerQuad {
      face: root
    }
  }

  // HUD layers line (Cube.layerBoxSummary): the FIRST shown delegate carries the
  // window size, capture item/implicit sizes, frameGeometry provenance and the
  // crop state. "" when nothing layers.
  function layerDebugSummary() {
    if (!root.active) {
      return "";
    }
    for (let i = 0; i < quads.count; ++i) {
      const quad = root.quadRef(i);
      if (quad !== null && quad.showLayer) {
        const b = quad.bboxState === "measured" || quad.bboxState === "off" ? quad.calibBox : null;
        const bb = b !== null && b !== undefined ? Math.round(b.x) + "," + Math.round(b.y) + " " + Math.round(b.w) + "x" + Math.round(b.h) : quad.bboxState;
        return "win=" + (quad.win !== null ? quad.win.width + "x" + quad.win.height : "?") + " item=" + Math.round(quad.itemSize.width) + "x" + Math.round(quad.itemSize.height) + " impl=" + Math.round(quad.implicitSize.width) + "x" + Math.round(quad.implicitSize.height) + " frame=" + quad.frameSource + " bb=" + bb;
      }
    }
    return "idle";
  }
}
