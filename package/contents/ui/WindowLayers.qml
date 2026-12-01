/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "layerGeometry.js" as LayerGeometry

// Window layers of ONE face (ADR-028 model H): order model, plate and gate
// accessors; delegates in LayerQuad/LayerMarker/LayerDash. Shown windows become
// quads pushed OUTWARDS (+z, face normal) by stacking rank (highest = closest);
// the face grab releases exactly layeredIds (holes), the face never moves. Step
// fitted to LAYER_DEPTH_CAP (outermost lands on cap); gap 0 -> +epsilon (flat
// parity). Plate: dark veil at z=-2, always Blend. Quads/plate fade with
// layerOpacity, never the face opacity. Ranks from orderById + revision, never
// delegate completion order; closed windows MUST leave the map (ids recycled).
// LOD: inactive faces = no quads + hidden plate; the grab is NEVER reduced.
// Qt trap: id must NOT be "layers" — Node carries an int member "layers" and
// unqualified refs resolve members before ids, so id "layers" reads as 1.
Node {
  id: root

  // Desktop this face shows (WindowFilterModel input) + 2D identity turning
  // global window rects into face-local px (same screenGeometry the grab uses).
  required property QtObject desktop
  required property size faceSize
  property rect screenGeometry: Qt.rect(0, 0, faceSize.width, faceSize.height)
  property string screenName: ""
  // Quad gate, resolved by Cube from WindowLayering + WindowLayerLodFaces
  // distance (false => zero nodes, visible effect).
  property bool active: false
  // Resolved by Cube via layerGeometry.js: requested step px (0-600) and plate
  // alpha (0-1). Budget is the fixed LAYER_DEPTH_CAP for every shape.
  property real layerGap: LayerGeometry.GAP_DEFAULT
  property real plateOpacity: LayerGeometry.PLATE_OPACITY_DEFAULT
  // Slab (ADR-028): thickness request (0-300, clamped by Cube) + edge colour.
  // Effective thickness computed HERE: clip = half the FITTED per-face step.
  // var, not real: a typed property coerces an unset raw to 0 and flattens the
  // slab (resolver-is-first-contact rule).
  property var layerThickness: LayerGeometry.THICKNESS_DEFAULT
  property color edgeColor: LayerGeometry.EDGE_COLOR_DEFAULT
  // Diagnostic (WindowLayerMarker): unlit red squares + dotted diagonals at each
  // layer centre. false => both Repeaters model 0 (zero nodes, pixel parity).
  property bool marker: false
  // Rim inset (WindowLayerRimMode): px per side or percent of centre->corner
  // (100 = full rect, 50 = halfway). Raw vars: unsaved key -> schema default.
  property var rimMode: LayerGeometry.RIM_MODE_PIXELS
  property var rimPercent: LayerGeometry.RIM_PERCENT_DEFAULT
  readonly property real rimModeResolved: LayerGeometry.rimMode(root.rimMode)
  readonly property real rimPercentResolved: LayerGeometry.rimPercent(root.rimPercent)
  // Meshes from SlabMesh.qml via Cube's Loader. null without QtQuick3D.Helpers:
  // dots stay, dashes/boxes do not exist.
  property Geometry dashMesh: null
  property Geometry slabBox: null
  // cos(face normal, live camera yaw), per delegate from Cube. Only the rim
  // SIDES read it: a turned-away closed box would leave floating dark bars.
  property real faceFacing: 1
  // Calibration seam, ONLY for scripts/check-layers.qml; runtime always uses the
  // formula (visibleSubRect). Qt trap: grabToImage on a Texture.sourceItem never
  // completes in KWin and disturbs the shared texture — no runtime path calls it.
  property var bboxProbe: null
  // Re-arm every shown delegate's seam measurement (gate/pixel probe inject the
  // seam on an already-built tree).
  function rearmMeasurement() {
    for (let i = 0; i < quads.count; ++i) {
      const quad = root.quadRef(i);
      if (quad !== null) {
        quad.scheduleMeasure();
      }
    }
  }
  // Effective thickness: min(request, fittedGap / 2).
  readonly property real layerSlabEff: LayerGeometry.thicknessEffective(root.layerThickness, root.fittedGap)
  // Shadow band request, resolved to 0-120 px (0 = no crop change).
  property var layerShadow: LayerGeometry.SHADOW_DEFAULT
  readonly property real shadowResolved: LayerGeometry.shadowUnits(root.layerShadow)
  // Rim sides visibility (smoothstep of faceFacing): ~90 deg / turned-away keeps
  // textured front/back, drops the side bar.
  readonly property real slabFacing: LayerGeometry.facingFade(root.faceFacing)
  // Effective on-screen box depth: thickness x facing. Collapsing DEPTH (never
  // the material pass) flattens the slab into its front/back pair on obliques.
  readonly property real slabDepth: root.layerSlabEff * root.slabFacing
  // Effective pile opacity (ScreenView animates): 1 at rest, rotation key while
  // turning. alphaMode reads THIS: >= 0.99 Mask (depth writes), below Blend.
  property real layerOpacity: 1

  // internalId -> stackingOrder over the layered windows of THIS face only.
  property var orderById: ({})
  // Bumped on every map change; depth bindings read it to re-evaluate (ranks
  // never depend on delegate completion order).
  property int revision: 0
  // Snapshot id -> true of windows with a quad: CubeFace feeds the face grab so
  // exactly these ids are released with wId = "".
  property var layeredIds: ({})

  // revision read registers the dependency on the in-place map (counts up only),
  // so every binding re-evaluates on note/forget.
  readonly property int maxRank: root.revision >= 0 ? Math.max(0, Object.keys(root.orderById).length - 1) : 0
  readonly property real fittedGap: LayerGeometry.fittedGap(root.layerGap, root.maxRank)

  function noteOrder(id, order) {
    if (id === null || id === undefined || order === undefined || order === null) {
      return;
    }
    if (root.orderById[id] === order) {
      return;
    }
    root.orderById[id] = order;
    root.revision += 1;
    root.refreshLayeredIds();
  }

  function forgetOrder(id) {
    if (id === null || id === undefined || !(id in root.orderById)) {
      return;
    }
    delete root.orderById[id];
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

  // Row centre in face px (Y flipped like the texture): ONE formula for quad,
  // marker and dashes, so the diagnostic never measures a different geometry.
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

  // Ladder depth of a row; one source for marker/dashes (the quad uses its own
  // captured winnerId/trackedId instead).
  function depthOf(w) {
    return root.revision >= 0 ? LayerGeometry.layerDepthOut(w !== null && w !== undefined ? root.rankOf(w.internalId) : 0, root.fittedGap) : LayerGeometry.LAYER_EPSILON;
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

  // Normalised delegate access (objectAt may yield null/undefined): one source
  // for the gate loops below.
  function quadRef(i) {
    const quad = quads.objectAt(i);
    return quad === undefined ? null : quad;
  }

  // The one window source (same three filters as the grab: activity, desktop,
  // screen). Discards are per-delegate (showLayer): the grab keeps dropped rows.
  KWinComponents.WindowFilterModel {
    id: windowFilter
    // Localized disable: org.kde.kwin registers types at RUNTIME inside kwin (no
    // static.qmltypes for standalone qmllint) — unresolved-type is allowed noise.
    // qmllint disable unresolved-type
    activity: KWinComponents.Workspace.currentActivity
    // qmllint enable unresolved-type
    desktop: root.desktop
    screenName: root.screenName
    windowModel: KWinComponents.WindowModel {}
  }

  // Diagnostic dots: one per layered row (LayerMarker.qml).
  Repeater3D {
    id: markers
    model: root.marker && root.active ? windowFilter : 0
    delegate: LayerMarker {
      face: root
    }
  }

  // Dotted diagonals of the same diagnostic (LayerDash.qml); without a mesh the
  // dots stay and the dashes do not exist.
  Repeater3D {
    id: dashes
    model: root.marker && root.active && root.dashMesh !== null && root.dashMesh !== undefined ? windowFilter : 0
    delegate: LayerDash {
      face: root
    }
  }

  // Veil just behind the face plane (z=-2): covers the grab holes so the solid
  // interior never shows, strictly behind every quad (those start at +epsilon).
  // Blend ALWAYS (uniform veil, nothing to depth-order); fades with the pile.
  Model {
    id: plate
    visible: root.active && root.plateOpacity > 0.001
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

  // model 0 while the face does not layer (flag off / outside LOD): zero quads,
  // zero captures, empty layeredIds, grab re-attaches every window (pixel parity).
  Repeater3D {
    id: quads
    model: root.active ? windowFilter : 0
    delegate: LayerQuad {
      face: root
    }
  }

  // --- gate accessors (scripts/check-layers.qml dumps the live tree) ---------
  readonly property int quadCount: quads.count
  function quadAt(i) {
    return quads.objectAt(i);
  }
  readonly property int markerCount: markers.count
  function markerAt(i) {
    return markers.objectAt(i);
  }
  readonly property int dashCount: dashes.count
  function dashAt(i) {
    return dashes.objectAt(i);
  }
  readonly property bool plateVisibleNow: plate.visible
  readonly property real plateZNow: plate.position.z
  // The face's effective thickness, live.
  readonly property real slabEffNow: root.layerSlabEff
  // Layers rendered as a real box: SHOWN + CALIBRATED delegates only
  // (pending/failed render flat).
  readonly property int boxLiveCount: {
    if (!(root.active && root.slabBox !== null && root.slabBox !== undefined && root.layerSlabEff > 0)) {
      return 0;
    }
    let n = 0;
    for (let i = 0; i < quads.count; ++i) {
      const quad = root.quadRef(i);
      if (quad !== null && quad.boxActive) {
        n += 1;
      }
    }
    return n;
  }
  // HUD slab line (Cube.layerBoxSummary): the FIRST shown delegate carries box
  // size, grab size, item/implicit sizes, frameGeometry provenance and effective
  // thickness. "" when nothing layers.
  function slabDebugSummary() {
    if (!root.active) {
      return "";
    }
    const mesh = root.slabBox !== null && root.slabBox !== undefined ? 1 : 0;
    for (let i = 0; i < quads.count; ++i) {
      const quad = root.quadRef(i);
      if (quad !== null && quad.showLayer) {
        const b = quad.bboxState === "measured" || quad.bboxState === "off" ? quad.calibBox : null;
        const bb = b !== null && b !== undefined ? Math.round(b.x) + "," + Math.round(b.y) + " " + Math.round(b.w) + "x" + Math.round(b.h) : quad.bboxState;
        return "box=" + Math.round(quad.scale.x * 100) + "x" + Math.round(quad.scale.y * 100) + " grab=" + (quad.win !== null ? quad.win.width + "x" + quad.win.height : "?") + " item=" + Math.round(quad.itemSize.width) + "x" + Math.round(quad.itemSize.height) + " impl=" + Math.round(quad.implicitSize.width) + "x" + Math.round(quad.implicitSize.height) + " frame=" + quad.frameSource + " eff=" + root.layerSlabEff.toFixed(1) + " mesh=" + mesh + " bb=" + bb;
      }
    }
    return "layers eff=" + root.layerSlabEff.toFixed(1) + " mesh=" + mesh;
  }
  // Live material reads: plate stays Blend always, fades plateOpacity x layerOpacity.
  readonly property string plateAlphaModeNow: plate.materials[0].alphaMode === PrincipledMaterial.Mask ? "mask" : plate.materials[0].alphaMode === PrincipledMaterial.Opaque ? "opaque" : plate.materials[0].alphaMode === PrincipledMaterial.Blend ? "blend" : "unknown"
  readonly property real plateOpacityNow: plate.materials[0].opacity
}
