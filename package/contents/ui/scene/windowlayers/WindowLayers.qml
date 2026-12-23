/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry

// Window layers of one face: one quad per layered window, pushed outwards by
// stacking rank; the grab releases exactly layeredIds as holes. LayerQuad
// owns the geometry: the flat quad on the tangent plane (WindowLayerDeform
// off), a bent patch on the ball and the drum, two halves split at the crease
// on the star. Quads and plate fade with layerOpacity, never face opacity.
//
// Qt trap: the id must not be "layers": Node has an int member "layers" and
// unqualified refs resolve members before ids, so id "layers" reads as 1.
Node {
  id: root

  // Desktop this face shows (filter input) and the 2D identity that turns
  // global window rects into face-local px.
  required property QtObject desktop
  required property size faceSize
  // Quads, plate and offsets are in face px: no extra scale or depth offset.
  property rect screenGeometry: Qt.rect(0, 0, faceSize.width, faceSize.height)
  property string screenName: ""
  // Shared global window list from Cube; the filter reads it instead of
  // owning a per-face model.
  property var windowModel: null
  // Quad activation, resolved by Cube from WindowLayering and the
  // WindowLayerLodFaces distance (false builds zero nodes).
  property bool active: false
  // Diagnostic green window borders on the quads (LayerQuad reads it via face).
  property bool diagnosticFrame: false
  // Step px (0-600) and plate alpha (0-1), resolved by Cube; fittedGap caps
  // the depth budget (LAYER_DEPTH_CAP) for every shape.
  property real layerGap: LayerGeometry.GAP_DEFAULT
  // Window slab depth in px (0 = flat windows): LayerQuad puts each flat
  // quad's front cover this far in front of its rear cover.
  property real windowLayerThickness: 0
  // Window slab edge treatment (resolved in Cube): a flat tint
  // (WindowLayerEdgeColor) instead of the folded capture stripe, and the
  // depth write (WindowLayerEdgeSolid) that makes the edge read solid. Read
  // by every LayerQuad, so the flat walls and the bent rim agree.
  property bool edgeColorOn: false
  property color edgeColor: "#8c8c8c"
  property bool edgeDepthWrite: true
  property real plateOpacity: LayerGeometry.PLATE_OPACITY_DEFAULT
  // Calibration seam, null at runtime: grabToImage never completes on a
  // Texture.sourceItem here, so the crop always uses the formula.
  property var bboxProbe: null
  // Effective pile opacity (ScreenView animates it): 1 at rest, rotation key
  // while turning. alphaMode reads it: Mask at >= 0.99, Blend below.
  property real layerOpacity: 1
  // Placement inputs, resolved by Cube from the ACTIVE meshes: surface is
  // "sphere", "cylinder", "star" or "flat"; deform off, or a zero radius,
  // half-span or angle, keeps every quad on the plane tangent to the face.
  property string surface: "flat"
  property bool deform: true
  property real sphereRadius: 0
  property real bandHalfSpan: 0
  property real cylinderRadius: 0
  property bool starPoint: false
  property real starAngle: 0
  // WindowWobble gate (LOD + flag, resolved in Cube) and the shared clock.
  property bool wobbleActive: false
  property real wobbleTime: 0
  // Set by the first bent quad whose patch fails to load: one journal line
  // per face, quads fall back to the flat quad.
  property bool bendWarned: false

  // internalId -> stackingOrder for this face, rebuilt from the live quads at
  // each flush (ids are global and never recycled; rows are).
  property var orderById: ({})
  // Bumped once per coalesced refresh; depth bindings read it as their
  // dependency, so ranks never depend on delegate completion order.
  property int revision: 0
  // Snapshot id -> true of windows with a quad: the face grab releases exactly
  // these ids with wId = "".
  property var layeredIds: ({})
  // One pending refresh per event-loop cycle: a burst of syncOrder calls costs
  // one map rebuild and one grab re-filter, not one per quad.
  property bool orderRefreshPending: false

  // The revision read is the dependency (it only counts up), so every binding
  // re-evaluates on each coalesced refresh.
  readonly property int maxRank: root.revision >= 0 ? Math.max(0, Object.keys(root.orderById).length - 1) : 0
  readonly property real fittedGap: LayerGeometry.fittedGap(root.layerGap, root.maxRank)

  function scheduleOrderRefresh() {
    if (root.orderRefreshPending) {
      return;
    }
    root.orderRefreshPending = true;
    // Qt.callLater drops the call if the face is destroyed before the tick.
    Qt.callLater(root.flushOrderRefresh);
  }

  function clearOrder() {
    // Empty maps are new identities: the grab binding re-filters every window
    // in the same frame, so no hole survives when layering turns off or expo
    // flattens the faces into the grid.
    root.orderById = {};
    root.layeredIds = {};
    root.revision += 1;
  }

  function flushOrderRefresh() {
    root.orderRefreshPending = false;
    if (!root.active) {
      root.clearOrder();
      return;
    }
    // Derived from the live delegates: a recycled row cannot strand its old
    // id or delete an entry another delegate registered.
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
    // Fresh object every time: the new identity emits the change signal the
    // grab binding listens to.
    const next = {};
    for (const id in root.orderById) {
      next[id] = true;
    }
    root.layeredIds = next;
  }

  // Leaving active (flag off, LOD drop, expo/unfold/Burn) drops the quad map
  // and releases every id from the grab immediately; a stale layeredIds map
  // would leave holes in DesktopView and hide the flat windows in expo.
  onActiveChanged: {
    if (root.active === true) {
      root.scheduleOrderRefresh();
    } else {
      root.clearOrder();
    }
  }

  // Row centre in face px (Y flipped like the texture), the one formula for
  // every quad.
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

  // rank = how many layered windows of this face stack below the given id.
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

  // Live quad feed for the floor mirror, which copies each real quad's shared
  // material and local transform; quadCount is quads.count.
  readonly property int quadCount: quads.count
  function quadAt(i) {
    return root.quadRef(i);
  }
  // Live plate feed for the floor mirror (transform and shared Blend material).
  readonly property alias plateNode: plate

  // The one window source (same activity, desktop and screen filters as the
  // grab); dropped rows stay there via the per-delegate showLayer.
  KWinComponents.WindowFilterModel {
    id: windowFilter
    activity: KWinComponents.Workspace.currentActivity // qmllint disable missing-property
    desktop: root.desktop
    screenName: root.screenName
    windowModel: root.windowModel
  }

  // Veil behind the grab holes (z=-2, always Blend, fades with the pile):
  // covers the solid interior without ever reaching in front of a quad.
  // Flat faces only: a rectangle would cut a lune, the drum's arc or a folded
  // panel, so curved faces keep their holes bare with deform on or off.
  Model {
    id: plate
    // Bindable colour/opacity for the floor mirror: QQuick3DModel::materials
    // cannot be read from a QML binding (QQmlExpression warning + stale veil).
    readonly property color plateColor: LayerGeometry.PLATE_COLOR
    readonly property real plateOpacityValue: root.plateOpacity * root.layerOpacity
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
        baseColor: plate.plateColor
        opacity: plate.plateOpacityValue
      }
    ]
  }

  // model 0 while the face does not layer (flag off / outside LOD): zero
  // quads and captures, so the grab keeps every window.
  // qmllint disable unqualified
  Repeater3D {
    id: quads
    model: root.active ? windowFilter : 0
    delegate: LayerQuad {
      face: root
    }
  }

  // HUD layers line (Cube.layerBoxSummary): the first shown delegate reports
  // sizes, frameGeometry provenance and crop state; "" while inactive, "idle"
  // when no window shows.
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
