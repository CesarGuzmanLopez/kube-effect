/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "layerGeometry.js" as LayerGeometry

// The window layers of ONE face (ADR-028 model H, as amended 2026-11-27:
// the stack travels OUTWARDS, +z along the face normal).
//
// The face itself does not move: it stays the surface of the shell, and its
// grab releases (wId = "", the null QUuid of KWin 6 — an integer 0 does NOT
// detach a thumbnail, doc/trucos-aprendidos.md section N) exactly the windows
// that win a quad here, leaving a transparent hole where each window used to
// be. The hole stays on purpose: without it the flat window in the grab and
// its quad would render twice.
//
// Why outwards (measured in the nested session, 3 desks, pitch=30, yaw=71,
// opacity 1.00, gap 120): with the stack pushed INWARDS the holes of the
// face showed the INTERIOR of the solid — white wedges of far quads/faces
// and the wallpaper label "ABA" mirrored through the gaps — and the windows
// read as sunk inside the cube. Outwards is the desk metaphor: every quad
// floats in front of its hole, the window with the HIGHEST stackingOrder is
// the CLOSEST to the observer. Accepted trade-off: orbiting, a quad can
// leave the silhouette of its face (windows floating over the desk — the
// requested look; the earlier exploration discarded outward quads only
// because that model had no holes and no veil to cross).
//
// Each quad is a "#Rectangle" Model scaled by the WINDOW size / 100, so one
// unit is one pixel (the same convention as the flat face, ARQUITECTURA 2.4
// "Units") and every quad covers exactly its own hole. Depth counts
// OUTWARDS and the WHOLE stack floats (third amendment, measured
// 2026-11-27: parking rank 0 at bare +epsilon made the maximized window
// read as "glued to the desktop all the time"): rank = how many windows of
// this face have a smaller stackingOrder, the bottom of the pile floats one
// fitted step off the face and every rank above rises one more step. The
// step is fitted (never clamped per layer): a stack that does not fit the
// cap keeps its order and the outermost layer lands EXACTLY on the cap;
// the step also separates the layers from the face itself. Only gap 0
// collapses everything back onto +epsilon (flat parity).
//
// The plate is the optional dark veil (WindowLayerPlateOpacity) just BEHIND
// the face plane (z = -2), in front of the interior: through the holes it is
// what the windows read against, and it is what stops the inside of the cube
// from showing through them.
//
// The slab (ADR-028 amendment 2026-11-28, rebuilt from zero; calibration
// pivot the SAME day): with an EFFECTIVE thickness above 0 a layer is the
// shared unit box of SlabMesh.qml sized and placed by a MEASUREMENT, not by
// a model: the nested retest disproved the "frame-sized item, aligned
// content, zero crop" derivation (the fourth failed mental model of the
// thumbnail class), the rim again separated from the visible body toward the
// right/bottom (Breeze asymmetry). So each delegate calibrates its own
// visible rect — and after the field test the SAME day it is DERIVED by
// formula, never grabbed: grabToImage on a Texture.sourceItem never
// completes in KWin AND disturbs the shared texture (the quads jumped
// during rotation; bb stayed pending forever — the overlay is what proved
// it). layerGeometry.visibleSubRect holds the algebra of the real class's
// paintedRect (v6.8.3, lines cited there): the painted frame lands centered
// on the item inset by (row − frame)/2 per side, both numbers QML-visible
// (row = x/y/width/height, frame = frameGeometry). The sub-rect drives
// BOTH the texture crop (front/back share the one Texture so the mirror
// survives) and the box rect (the canto hugs the painted body, A2; the
// front covers exactly the content the flat twin shows at the same place
// and size, A1). Seam states (gate only): pending -> flat (no rim);
// full body == item (frameless/maximized) -> identity crop, box == item
// (A6); failed grab -> flat with a visible flag (never a silent OK). The
// runtime formula costs NOTHING per frame (pure arithmetic on two QML
// rects, re-evaluated on size changes through bindings); the face grab
// twin is untouched, the LOD still rules the live cost. The box CENTRES so
// its FRONT lands on the ladder (z =
// layerDepthOut - eff/2): the cap and the no-crossing guarantee are
// measured at the front, and eff <= fittedGap/2
// (layerGeometry.thicknessEffective) makes two consecutive slabs
// impossible to intersect (A3). Subsets 0/1 (front/back) share the ONE
// textured material — the back reads mirrored through the static UVs and
// the viewpoint, one capture per layer (A4); subset 2 (the sides) is the
// lit edge material (Fragment + the camera headlight that ScreenView
// instantiates ONLY while WindowLayering is on, so the virgin cube never
// sees a light node, A5). All three box materials are BackFaceCulling
// (the NoCulling variant leaked the black interior through the buffer's
// transparent pixels, measured 2026-11-28). With eff 0 or a
// missing QtQuick3D.Helpers module (Cube's Loader degrades the mesh to
// null, ONE warn) the Model keeps the built-in #Rectangle with NoCulling:
// pixel-for-pixel the flat quad model, no compilation needed anywhere.
//
// Quads and plate fade with the LAYER opacity
// (WindowLayerRotationOpacity while rotating, 1 at rest) instead of the face
// opacity: with the default 0.7 equal to the face rotation default the whole
// pile fades exactly like the face while turning (the ADR-021 behaviour),
// and with the flag off the key is inert — the windows are pixels of the
// face grab and share the desktop's transparency exactly.
//
// Discards (ADR-028 rule 4): minimized windows do not exist (same as the
// flat grab) and docks/panels plus the desktop (wallpaper) window stay
// FLAT in the grab — releasing one of those would open a hole with no quad
// behind it (a hole in the shell). A window whose wrapper exposes no
// width/height (an unexpected older KWin) fails the width > 0 test and is
// NOT layered either: the safe side of the model is always "fewer holes,
// never a hole without a quad". The KWin 6.8 scripting Window is measured
// to expose x/y/width/height/internalId/stackingOrder/minimized/dock/
// desktopWindow; only the first five are guaranteed here (the existing
// DesktopView reads x/y/minimized/internalId/stackingOrder), the rest are
// read as optional booleans where undefined simply means "not set".
//
// Deterministic order (ARQUITECTURA 2.4 "Consejos"): ranks never depend on
// the completion order of the delegates. The component keeps a map
// internalId -> stackingOrder plus a revision counter, and every depth
// binding re-evaluates through that counter; the delegates feed the map
// (on completion, on stackingOrderChanged and on show/hide transitions).
// Closed windows MUST leave the map: internalId values are recycled, and a
// stale entry would hand the next window with that id a wrong rank — so the
// id is captured at completion (the row's window may already be null when
// the delegate is destroyed) and pruned in onDestruction.
//
// layeredIds is published as a data-derived snapshot (an object id -> true,
// rebuilt inside noteOrder/forgetOrder, never read back from the grab), so
// CubeFace can bind the face DesktopView to it without creating a binding
// cycle: grab holes follow the model data, never the other way around.
//
// LOD (ADR-028 rule 3): the Cube resolves the per-face decision into
// `active`. Inactive faces instantiate NO quads (Repeater3D model 0 — the
// delegates die, the map empties and the grab keeps every window: pixel
// parity with the cube of before) and hide the plate. The face grab itself
// is NEVER reduced by the LOD (ADR-023 stands): an instantiated quad costs
// one capture per frame even when culled, which is exactly why the LOD
// gates instantiation and not painting.
Node {
  // The id is deliberately NOT "layers": QtQuick3D Node carries an
  // int member named layers (rendering layer, default 1) and unqualified
  // references inside a component resolve MEMBERS BEFORE IDS, so an id
  // layers would silently become the number 1 in every delegate binding
  // (measured: "Property 'rankOf' of object 1 is not a function").
  id: root

  // The desktop this face shows (required by WindowFilterModel) and the
  // 2D identity the quads need to turn global window rects into face-local
  // px (the same screenGeometry the face grab uses).
  required property QtObject desktop
  required property size faceSize
  property rect screenGeometry: Qt.rect(0, 0, faceSize.width, faceSize.height)
  property string screenName: ""
  // Instantiate quads at all? Resolved by Cube from WindowLayering and the
  // WindowLayerLodFaces distance (false => zero nodes with a visible effect).
  property bool active: false
  // Resolved by Cube through layerGeometry.js: the requested step in px
  // (already clamped 0-600) and the plate alpha (0-1). Raw kwinrc values
  // never reach this component. The budget needs no wiring any more: since
  // the amendment the stack travels outwards and the cap (LAYER_DEPTH_CAP)
  // is the same fixed budget for every shape.
  property real layerGap: LayerGeometry.GAP_DEFAULT
  property real plateOpacity: LayerGeometry.PLATE_OPACITY_DEFAULT
  // Slab (ADR-028 amendment 2026-11-28): the thickness REQUEST already
  // clamped 0-300 by Cube (default 0 when the kwinrc key was never saved),
  // the resolved edge colour and the shared unit box Cube's Loader exposes
  // (null without QtQuick3D.Helpers -> every layer stays the flat quad). The
  // EFFECTIVE thickness is computed HERE because the clip is half the FITTED
  // step, and the fitted step is per face (maxRank). layerThickness is var,
  // not real: a typed property would coerce an unset raw to 0 and silently
  // flatten the slab (the measured unset-key bug of the reverted attempt) —
  // the resolver-is-the-first-contact rule again.
  property var layerThickness: LayerGeometry.THICKNESS_DEFAULT
  property color edgeColor: LayerGeometry.EDGE_COLOR_DEFAULT
  // Diagnostic (WindowLayerMarker, ADR-028): an unlit red square at the
  // GEOMETRIC CENTRE of every layer — the same row-centre formula the slab
  // uses, one pixel in front of the layer's own face. With false the markers
  // Repeater3D has model 0: zero nodes, pixel parity. It exists to answer by
  // eye whether a rim that looks offset is offset in the geometry (the dot
  // misses the visible body) or only in perspective (the dot is centred).
  property bool marker: false
  // The rim inset, two modes (WindowLayerRimMode): pixels per side
  // (layerShadow) or percent of the centre->corner distance
  // (rimPercent: 100 = full rect, 50 = halfway). Raw vars: an unsaved key
  // lands on the schema default, never on the range floor.
  property var rimMode: LayerGeometry.RIM_MODE_PIXELS
  property var rimPercent: LayerGeometry.RIM_PERCENT_DEFAULT
  readonly property real rimModeResolved: LayerGeometry.rimMode(root.rimMode)
  readonly property real rimPercentResolved: LayerGeometry.rimPercent(root.rimPercent)
  // The dotted-diagonals mesh built by SlabMesh.qml (ProceduralMesh.Lines,
  // 4 x DASH_STEPS segments from the centre to the corners of the unit
  // square). null without QtQuick3D.Helpers: the dots stay, the dashes
  // simply do not exist (the diagnostic degrades, the effect survives).
  property Geometry dashMesh: null
  property Geometry slabBox: null
  // How much this face faces the camera, cos of the angle between its
  // normal and the live camera yaw (Cube computes it per delegate; 1 = the
  // face is the one being looked at, <= 0 = it points away). Only the rim's
  // SIDES read it (field 2026-11-28: the closed box of a face turned away
  // leaves just its dark sides on screen — floating black bars over the
  // neighbouring faces). Front, back, crop and the ladder never read it.
  property real faceFacing: 1
  // Test seam for the CALIBRATION, used ONLY by scripts/check-layers.qml:
  // with a probe the delegates take their bbox from it (the gate exercises
  // the measured/pending/failed states deterministically); with null — the
  // RUNTIME always — they use the FORMULA (visibleSubRect). Grabbing a
  // Texture.sourceItem is poison (render-control clash + texture disturbs
  // position; field 2026-11-28), so no runtime path touches grabToImage.
  property var bboxProbe: null
  // Re-arm every shown delegate's seam measurement (used by the gate
  // and the pixel probe after injecting the seam on an already-built tree).
  function rearmMeasurement() {
    for (let i = 0; i < quads.count; ++i) {
      const quad = quads.objectAt(i);
      if (quad !== null && quad !== undefined) {
        quad.scheduleMeasure();
      }
    }
  }
  readonly property real layerSlabEff: LayerGeometry.thicknessEffective(root.layerThickness, root.fittedGap)
  // The shadow band resolved (0-120 px, default 0 = no crop change). var on
  // the raw property: an unsaved key must land on the schema default, never
  // on the range floor (the measured unset-key bug of the reverted attempt).
  property var layerShadow: LayerGeometry.SHADOW_DEFAULT
  readonly property real shadowResolved: LayerGeometry.shadowUnits(root.layerShadow)
  // The rim's SIDES visibility (0..1, smoothstep in layerGeometry.js): the
  // thickness reads while its face reads; a face at ~90 deg or turned away
  // keeps the textured front/back (still correct) and drops the bar.
  readonly property real slabFacing: LayerGeometry.facingFade(root.faceFacing)
  // The EFFECTIVE depth of the box on screen: the resolved thickness scaled
  // by the facing. Collapsing the DEPTH (never the material pass: the whole
  // box stays in one Mask/Blend pass, ADR-026) flattens the slab into its
  // own front/back pair on oblique faces — no bare side bar survives — and
  // the front still lands exactly on the ladder because position.z shifts
  // by half of THIS depth below.
  readonly property real slabDepth: root.layerSlabEff * root.slabFacing
  // The EFFECTIVE opacity of the pile, animated by ScreenView with the very
  // faceOpacity mechanism (Constants.faceOpacity(1, resolved
  // WindowLayerRotationOpacity, cubeMoving) + FaceFadeMs): 1 at rest, the
  // key's value while turning (0.7 default == the face rotation default).
  // The alphaMode threshold reads THIS value: at >= 0.99 (rest, or the key
  // at 1.0 even while turning) the quads are Mask; below, Blend — the face
  // opacity no longer fades the pile (the key owns that). Inert while the
  // flag is off: no quads exist and the face materials never read it.
  property real layerOpacity: 1

  // internalId -> stackingOrder over the layered windows of THIS face only.
  property var orderById: ({})
  // The revision counter every depth binding reads to re-evaluate when the
  // map changes (the delegates' own bindings would otherwise cache a rank
  // computed from a half-filled map).
  property int revision: 0
  // Snapshot id -> true of the windows that have a quad: CubeFace feeds it
  // to the face grab so exactly these ids are released with wId = "".
  property var layeredIds: ({})

  // The `root.revision >= 0` term is not a condition: it is the read that
  // registers the dependency on the in-place map (revision only counts up),
  // so every binding here re-evaluates when any delegate notes/forgets an
  // order — ranks never depend on the completion order of the delegates.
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
    // A fresh object every time: assigning a new identity emits the change
    // signal the face grab binding listens to (mutating in place would not).
    const next = {};
    for (const id in root.orderById) {
      next[id] = true;
    }
    root.layeredIds = next;
  }

  // The row centre in face pixels (Y flipped like the face texture): the
  // single source of truth for BOTH the layer quad and the marker, so the
  // diagnostic can never measure a different formula than the slab uses.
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

  // The one window source of the effect (same three filters as the face
  // grab: activity, desktop, screen). The discards are NOT here: they are
  // per-delegate (showLayer), because the grab must keep showing them.
  KWinComponents.WindowFilterModel {
    id: windowFilter
    // Localized disable, NOT file-wide: org.kde.kwin registers its types at
    // RUNTIME inside the kwin binary (there are no static .qmltypes for a
    // standalone qmllint), so "Type not found in namespace" on
    // KWinComponents.Workspace is the documented noise class of the Makefile
    // QMLLINT_ALLOWED list — here only to keep the new-code Sonar gate clean
    // without flagging the sibling lines (identical warnings in main.qml,
    // ScreenView.qml and DesktopView.qml stay untouched as old code).
    // qmllint disable unresolved-type
    activity: KWinComponents.Workspace.currentActivity
    // qmllint enable unresolved-type
    desktop: root.desktop
    screenName: root.screenName
    windowModel: KWinComponents.WindowModel {}
  }

  // The diagnostic markers (WindowLayerMarker): one unlit red square per
  // LAYERED row, at the row centre the slab itself uses (root.rowCenterX/Y)
  // and one unit in front of that layer's ladder depth. Separate Repeater3D
  // on purpose: a child of the quad would inherit its scale (a 1600 px row
  // would blow the dot up 16x). With the key off the model is 0 — zero
  // nodes, pixel parity, nothing to measure.
  Repeater3D {
    id: markers
    model: root.marker && root.active ? windowFilter : 0
    delegate: Model {
      id: mark

      required property var model

      readonly property QtObject win: model.window !== null && model.window !== undefined ? model.window : null
      // Exactly the row the quad layer takes (ADR-028 discards): a hidden
      // row has no dot either.
      readonly property bool showLayer: win !== null && win.minimized !== true && win.width > 0 && win.height > 0 && win.dock !== true && win.desktopWindow !== true
      // The same ladder as the quad (revision read registers the rank map).
      readonly property real depth: root.revision >= 0 ? LayerGeometry.layerDepthOut(win !== null ? root.rankOf(win.internalId) : 0, root.fittedGap) : LayerGeometry.LAYER_EPSILON

      visible: showLayer
      pickable: false
      castsShadows: false
      receivesShadows: false
      source: "#Rectangle"
      position: Qt.vector3d(root.rowCenterX(win), root.rowCenterY(win), depth + LayerGeometry.MARKER_Z)
      scale: Qt.vector3d(LayerGeometry.MARKER_SIZE / 100, LayerGeometry.MARKER_SIZE / 100, 1)
      materials: [
        PrincipledMaterial {
          lighting: PrincipledMaterial.NoLighting
          cullMode: Material.NoCulling
          // Opaque: the dot writes depth like the windows around it, so it
          // is occluded by nearer geometry instead of floating over all of
          // them — a diagnostic must not lie about depth.
          alphaMode: PrincipledMaterial.Opaque
          baseColor: "#ff2222"
          opacity: 1
        }
      ]
    }
  }

  // The dotted diagonals of the same diagnostic: from the row centre to the
  // four corners of the row rect, so the picture itself says where the
  // window's geometry actually is (a rim that does not meet the corner of
  // the X is a rim placed on a different rect — measured, not argued).
  // Same row-centre formula as the dot and the slab; the mesh is the unit
  // square scaled to the row, so the dashes stretch with the window.
  Repeater3D {
    id: dashes
    // No mesh (QtQuick3D.Helpers missing) -> the dots stay and the dashes
    // simply do not exist: the diagnostic degrades, the effect survives.
    model: root.marker && root.active && root.dashMesh !== null && root.dashMesh !== undefined ? windowFilter : 0
    delegate: Model {
      id: dash

      required property var model

      readonly property QtObject win: model.window !== null && model.window !== undefined ? model.window : null
      readonly property bool showLayer: win !== null && win.minimized !== true && win.width > 0 && win.height > 0 && win.dock !== true && win.desktopWindow !== true
      readonly property real depth: root.revision >= 0 ? LayerGeometry.layerDepthOut(win !== null ? root.rankOf(win.internalId) : 0, root.fittedGap) : LayerGeometry.LAYER_EPSILON

      visible: showLayer
      pickable: false
      castsShadows: false
      receivesShadows: false
      source: ""
      geometry: root.dashMesh
      position: Qt.vector3d(root.rowCenterX(win), root.rowCenterY(win), depth + LayerGeometry.DASH_Z)
      scale: Qt.vector3d(win !== null && win.width > 0 ? win.width / 100 : 1, win !== null && win.height > 0 ? win.height / 100 : 1, 1)
      materials: [
        DefaultMaterial {
          // Unlit solid: a diagnostic must not react to the headlight the
          // rim uses, and it must never be cropped by an alpha cutoff.
          lighting: DefaultMaterial.NoLighting
          // DefaultMaterial's colour name is diffuseColor (baseColor belongs
          // to PrincipledMaterial): the property-name trap the project has
          // already paid twice. A wrong name here fails the whole load.
          diffuseColor: "#ffee00"
        }
      ]
    }
  }

  // The veil just behind the face plane (z = -2, the amended ARQUITECTURA
  // 2.4 rule): it veils the grab holes so the interior of the solid never
  // shows through them, and it stays strictly behind every quad (those start
  // at +epsilon). Plain dark colour, two-sided like the face it backs;
  // visible only while the face instantiates layers at all.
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
        // Blend ALWAYS by design: a uniform veil colour with no content to
        // order, so the opaque-pass trick the quads use (threshold + depth
        // writes) buys nothing here and Mask would snap the veil opaque over
        // its own alpha. Fades with the pile (layerOpacity), never with the
        // face: plateOpacity x layerOpacity.
        alphaMode: PrincipledMaterial.Blend
        baseColor: LayerGeometry.PLATE_COLOR
        opacity: root.plateOpacity * root.layerOpacity
      }
    ]
  }

  Repeater3D {
    id: quads
    // model 0 while the face does not layer (flag off or outside the LOD):
    // zero quads, zero captures, and the map/prune paths leave layeredIds
    // empty, so the face grab re-attaches every window (pixel parity).
    model: root.active ? windowFilter : 0
    delegate: Model {
      id: layer

      required property var model
      required property int index

      readonly property QtObject win: model.window !== null && model.window !== undefined ? model.window : null
      // The ITEM rect in face-local pixels (centred like the face grab, Y
      // flipped): what the flat twin and the un-calibrated quad cover.
      // WHICH RECT — the header lesson, and its limit: window.h:143-164
      // documents x/y/width/height as the frame geometry (:612) and there is
      // NO plain "geometry" on the scripting class (that name belongs to
      // EffectWindow, the wrong class of the old stub); yet the nested
      // retest of 2026-11-28 measured the visible body INSET inside the
      // thumbnail's own painting (the rim separated right/bottom, Breeze
      // asymmetry) — the fourth failed mental model of this class
      // (boundsMax, geometry-vs-frameGeometry, crop-comprimido, cero-crop).
      // Conclusion pinned by ADR-028: the visible rect is DERIVED by formula
      // (visibleSubRect below, the paintedRect algebra), never grabbed; the
      // bbox state below exists only for the gate seam. The row rect anchors
      // it (identity when it already covers the frame, A6).
      // ONE formula for the row centre, shared with the marker diagnostic
      // (root.rowCenterX/Y): the dot and the slab can never drift apart.
      readonly property real localX: root.rowCenterX(win)
      readonly property real localY: root.rowCenterY(win)
      // Diagnostic for the overlay and the gate: does the wrapper expose a
      // usable frameGeometry Q_PROPERTY at all? Pure provenance (the
      // geometry never branches on it — the FORMULA decides); a wrapper
      // without it (the noframe scenario) reads "grab".
      readonly property bool framePropAgrees: win !== null && win.frameGeometry !== undefined && win.frameGeometry !== null && win.frameGeometry.width > 0 && win.frameGeometry.height > 0
      readonly property string frameSource: framePropAgrees ? "frameGeometry" : "grab"
      // Raw stacking order; the ROW index is only the tie-breaker of a
      // wrapper without the property (never expected, never hole-y: the
      // rank math below still produces distinct depths per order).
      readonly property int order: win !== null && win.stackingOrder !== undefined && win.stackingOrder !== null ? win.stackingOrder : index
      // Discards (ADR-028 rule 4): minimized does not exist, docks/panels
      // and the desktop window stay flat in the grab, an empty window
      // cannot win a hole. Optional flags are tested "not equal to true": a
      // wrapper without the property behaves as not-a-dock, and width/height
      // (undefined > 0 is false) then fail the size test — the safe side.
      readonly property bool showLayer: win !== null && win.minimized !== true && win.width > 0 && win.height > 0 && win.dock !== true && win.desktopWindow !== true
      // Guard-read on root.revision (same pattern as maxRank): the binding
      // re-evaluates whenever the rank map changes, keeping the fitted step
      // and the depth of THIS quad in sync with the others without a bare
      // statement qmllint would flag.
      readonly property real layerDepthOut: root.revision >= 0 ? LayerGeometry.layerDepthOut(root.rankOf(layer.winnerId()), root.fittedGap) : LayerGeometry.LAYER_EPSILON
      // The slab decision of THIS delegate: a box only with real thickness
      // AND the shared mesh loaded (Cube's Loader); otherwise the exact flat
      // quad of the amended model (source "#Rectangle", NoCulling, z on the
      // ladder). eff 0 is flat parity by definition (A3).
      readonly property real slabEff: root.layerSlabEff
      // CALIBRATION state (ADR-028, FINAL form 2026-11-28 after the field
      // test): runtime uses the FORMULA (formulaBox below), never a grab
      // (grabToImage on a sourceItem never completes and disturbs the
      // shared texture — position jumps, bb=pending forever, both measured
      // in the nested session). bbox/bboxFailed/measureCalls exist ONLY
      // for the harness seam (scripts/check-layers.qml exercises the
      // gate states):
      //   pending  (seam has not answered) -> FLAT, never a detached canto;
      //   measured -> crop + box follow the seam rect (front/back share the
      //            one Texture and therefore the one crop, mirror kept);
      //   full     (frameless/maximized, A6) -> identity crop, box == item;
      //   failed   (seam returned null) -> FLAT with a visible flag.
      property var bbox: null
      property bool bboxFailed: false
      property int measureCalls: 0
      // The runtime frame size for the formula (the scripting
      // frameGeometry Q_PROPERTY, window.h:612; a wrapper without it keeps
      // the row size -> extra 0 -> identity, the frame=grab fallback).
      readonly property real fgW: win !== null && win.frameGeometry !== undefined && win.frameGeometry !== null && win.frameGeometry.width > 0 ? win.frameGeometry.width : win !== null ? win.width : 0
      readonly property real fgH: win !== null && win.frameGeometry !== undefined && win.frameGeometry !== null && win.frameGeometry.height > 0 ? win.frameGeometry.height : win !== null ? win.height : 0
      // The FORMULA sub-rect (visibleSubRect, v6.8.3 paintedRect algebra:
      // the painted frame lands centered on the item inset by (row − frame)/
      // 2 per side, the L/R split cancelling): the runtime calibration —
      // NEVER a grab (field: grabToImage on a Texture.sourceItem never
      // completes and disturbs the shared texture, so the quads jumped).
      // extra 0 (frameless/maximized) returns the full item -> identity
      // crop + box == item (A6); a degenerate row returns null -> flat.
      // The band only applies where a shadow EXISTS: a maximized,
      // fullscreen or borderless window has none (window.h: maximizeMode
      // :673, fullScreen :412, noBorder :645), and cropping it would cut
      // real content. A wrapper without the properties reads "not
      // maximized" (undefined > 0 is false) — the band then applies, which
      // is the safe side for the ordinary decorated window.
      readonly property real shadowBand: win !== null && (win.maximizeMode > 0 || win.fullScreen === true || win.noBorder === true) ? 0 : root.shadowResolved
      // The size-mismatch probe (the user's hypothesis: "the size is applied
      // at a different moment"): the C++ class sets the item's IMPLICIT size
      // from frameGeometry (updateImplicitSize, wti.cpp:399-405) while our
      // binding sets its EXPLICIT width/height from the row. If those two
      // ever differ, the texture's FBO and the painted rect disagree and the
      // body lands inset — the overlay prints both so the hypothesis is
      // answered with numbers, not argued.
      readonly property size itemSize: Qt.size(thumbItem.width, thumbItem.height)
      readonly property size implicitSize: Qt.size(thumbItem.implicitWidth, thumbItem.implicitHeight)
      readonly property var formulaBox: win !== null && win.width > 0 && win.height > 0 ? LayerGeometry.visibleSubRect(win.width, win.height, layer.fgW, layer.fgH) : null
      readonly property bool seamActive: root.bboxProbe !== null && root.bboxProbe !== undefined
      readonly property bool bboxMeasured: bbox !== null && bbox !== undefined && !bboxFailed
      // The box that drives crop/rect: the seam measurement when a probe is
      // wired (gate scenarios keep pending/failed semantics), the formula
      // otherwise (runtime: always ready, bb=off).
      readonly property var calibBox: LayerGeometry.applyRimInset(seamActive ? (bboxMeasured ? bbox : null) : formulaBox, root.rimModeResolved, layer.shadowBand, root.rimPercentResolved)
      readonly property bool calibrated: calibBox !== null && calibBox !== undefined
      readonly property bool bboxFull: calibrated && win !== null && LayerGeometry.bboxIsFull(calibBox, win.width, win.height)
      readonly property string bboxState: seamActive ? (bboxFailed ? "failed" : bboxMeasured ? (bboxFull ? "full" : "measured") : slabEff > 0 ? (showLayer ? "pending" : "off") : "idle") : calibrated ? (bboxFull ? "off-full" : "off") : "idle"
      // The SHAPE decision (box vs flat quad) reads the calibration state;
      // the DEPTH decision does not (see the position binding — the ladder
      // is law in every state). box only with real thickness, the shared
      // mesh (Cube's Loader), a SHOWN row and a calibrated rect: runtime
      // (formula) ready from the first frame; seam scenarios keep
      // pending/failed as flat. eff 0 is flat parity by definition (A3).
      // showLayer in the conjunction: hidden dropped rows must never count
      // as boxes (the boxLiveCount mirror reads this property).
      readonly property bool boxActive: root.slabBox !== null && root.slabBox !== undefined && layer.slabEff > 0 && layer.showLayer && layer.calibrated
      readonly property var texUv: layer.boxActive && !layer.bboxFull && win !== null ? LayerGeometry.bboxToUv(layer.calibBox, win.width, win.height) : null
      readonly property var boxRect: layer.boxActive && win !== null ? LayerGeometry.bboxSceneRect(layer.calibBox, localX, localY, win.width, win.height) : null
      // Captured while the window still exists: onDestruction may already
      // face a null row, and the id is still needed to prune the map.
      property var trackedId: null
      // The face desktop re-exposed for picking: a click on a quad selects
      // the desktop of its face (ADR-028 rule 5; activating the clicked
      // window itself is future work of the native module).
      readonly property QtObject desktop: root.desktop

      function winnerId() {
        if (layer.win !== null) {
          layer.trackedId = layer.win.internalId;
        }
        return layer.trackedId;
      }

      function syncOrder() {
        const id = layer.winnerId();
        if (layer.showLayer) {
          root.noteOrder(id, layer.order);
        } else {
          root.forgetOrder(id);
        }
      }

      // THE RUNTIME NEVER CALLS grabToImage (field 2026-11-28: on a
      // Texture.sourceItem it never completes AND disturbs the shared
      // texture — the quads jumped during rotation). Only the seam feeds
      // measurements, for scripts/check-layers.qml; without a probe this
      // does nothing at all (clause (o) pins measureCalls == 0 runtime).
      function scheduleMeasure() {
        if (root.bboxProbe === null || root.bboxProbe === undefined) {
          return;
        }
        if (root.layerSlabEff <= 0 || !layer.showLayer) {
          return;
        }
        measure();
      }

      // undefined = "not measured yet" (the grab has not answered); null or
      // a degenerate rect = failed calibration (the documented flat
      // fallback, flagged — never silent).
      function applyBox(box) {
        if (box === undefined) {
          return;
        }
        if (box === null || !(box.w > 0) || !(box.h > 0) || !(box.x >= 0) || !(box.y >= 0)) {
          layer.bboxFailed = true;
          return;
        }
        layer.bboxFailed = false;
        layer.bbox = {
          x: box.x,
          y: box.y,
          w: box.w,
          h: box.h
        };
      }

      function measure() {
        layer.measureCalls += 1;
        applyBox(root.bboxProbe(layer));
      }

      visible: showLayer
      pickable: true
      castsShadows: false
      receivesShadows: false
      // One Model per layer: the shared unit box scaled to the FRAME rect
      // x eff (Qt requires an empty source when a custom geometry is used —
      // the CubeFace/arc rule), or the exact flat built-in quad.
      source: layer.boxActive ? "" : "#Rectangle"
      geometry: layer.boxActive ? root.slabBox : null
      // The flat quad keeps the full item rect (pixel parity with the twin
      // of the last commits). The box spans the DERIVED body rect in face
      // units (1 unit = 1 px) x the EFFECTIVE thickness (the unit depth is
      // 100, so scale eff/100); a full (frameless) bbox gives the item rect
      // back, A6 identity. The flat quad's z scale stays 1 — unused.
      scale: Qt.vector3d(layer.boxActive && layer.boxRect !== null ? layer.boxRect.w / 100 : win !== null && win.width > 0 ? win.width / 100 : 1, layer.boxActive && layer.boxRect !== null ? layer.boxRect.h / 100 : win !== null && win.height > 0 ? win.height / 100 : 1, layer.boxActive ? root.slabDepth / 100 : 1)
      // THE LADDER IS UNCONDITIONAL (field rule 2026-11-28, the hard lesson:
      // coupling the ORDER to the canto calibration killed the whole feature
      // in runtime — pending layers fell to one plane, no rank separation,
      // no parallax, no stacking order). position.z is ALWAYS layerDepthOut
      // (rank ladder, fitted step, cap, strict monotony); the ONLY state
      // influence on z is the box's own half-thickness shift (the FRONT
      // still lands ON the ladder, A3: cap and no-intersection measured at
      // the front). x/y, source and crop are the state-dependent parts:
      // off/pending/failed keep the item centre and rect (the flat quad of
      // the amended model, ordered by rank); measured/full move the canto
      // onto the calibrated body (A2). Gap 0 collapses every rank onto
      // +epsilon (flat parity, gate (e)) — in every state alike.
      position: Qt.vector3d(layer.boxActive && layer.boxRect !== null ? layer.boxRect.x : localX, layer.boxActive && layer.boxRect !== null ? layer.boxRect.y : localY, layer.boxActive ? layerDepthOut - root.slabDepth / 2 : layerDepthOut)
      // The textured material lives on a delegate PROPERTY because the box
      // lists it TWICE (subsets 0 = front and 1 = back share the exact same
      // material object — and through it the exact same Texture): the mirror
      // is a consequence of the static per-position UVs and the viewpoint,
      // one capture per layer, never a second grab and never a coloured
      // back (that variant read as a dark slab, measured 2026-11-28).
      property PrincipledMaterial frontMat: PrincipledMaterial {
        lighting: PrincipledMaterial.NoLighting
        // The face/quad stays two-sided exactly like the flat model when
        // there is no box; a CLOSED box must cull — NoCulling let the far
        // inner walls render over the near skin through the buffer's
        // transparent pixels (the measured black bezel, 2026-11-28).
        cullMode: layer.boxActive ? Material.BackFaceCulling : Material.NoCulling
        // The ADR-026 threshold over the LAYER opacity (measured, the
        // amendment to the amendment): a quad's sort centroid carries the
        // window's lateral offset, so the transparent-pass centroid order
        // does NOT follow the rank — at oblique angles at rest a lower
        // rank painted over the top one. While the pile is effectively
        // opaque (rest, or WindowLayerRotationOpacity 1.0 turning) the
        // quad joins the OPAQUE pass with depth writes: real geometry
        // settles the overlap (the outermost wins the pixel). Below
        // 0.99 it is Blend again with the fade, and the residual centroid
        // swaps last only WHILE turning (documented accepted behaviour).
        // Unlike the face Mask (bounded to the cylinder, where the flat
        // pile never overlapped), the quads always overlap each other at
        // oblique angles, so the threshold applies on every shape.
        alphaMode: layerOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
        // Pinned explicitly (the face argument: never rely on a Qt
        // default moving the hard/soft edge). Trade-off measured: at rest
        // the AA window edge/shadow cuts hard at the cutoff, same class
        // as the cylinder face holes (ADR-026).
        alphaCutoff: 0.5
        opacity: root.layerOpacity
        baseColorMap: Texture {
          id: winTex
          // The crop is the runtime FORMULA rect (optionally inset by the
          // user's %/px rim setting), normalised to this Texture's transform
          // (uv = position + meshUV * scale, origin bottom-left: bboxToUv
          // flips V). Identity (0/1) while pending, failed or full (A6).
          // In the gate the seam can inject a measured bbox; the runtime
          // NEVER grabs (clause (o)).
          positionU: layer.texUv !== null && layer.texUv !== undefined ? layer.texUv.u0 : 0
          scaleU: layer.texUv !== null && layer.texUv !== undefined ? layer.texUv.su : 1
          positionV: layer.texUv !== null && layer.texUv !== undefined ? layer.texUv.v0 : 0
          scaleV: layer.texUv !== null && layer.texUv !== undefined ? layer.texUv.sv : 1
          // ONE WindowThumbnail per layer, shared by the front and the
          // back subset of the box: the mirror is static UVs + viewpoint,
          // never a second capture. (The alpha-rim ShaderEffect was tried
          // and removed: Qt 6 needs a preprocessed .qsb, which would add a
          // compile step — see ADR-028.)
          sourceItem: KWinComponents.WindowThumbnail {
            id: thumbItem
            wId: layer.showLayer && layer.win !== null ? layer.win.internalId : ""
            width: layer.win !== null && layer.win.width > 0 ? layer.win.width : 1
            height: layer.win !== null && layer.win.height > 0 ? layer.win.height : 1
          }
        }
      }
      // Subset 2 (the four SIDES): the edge colour, lit. FRAGMENT lighting
      // on the rim only (measured 2026-11-28: an unlit flat colour "reads
      // as a shadow, not a solid") — the camera-anchored headlight
      // ScreenView instantiates ONLY while WindowLayering shades the four
      // edge orientations differently. roughness keeps it matte plastic,
      // never a mirror; baseColor (not diffuseColor: that name belongs to
      // DefaultMaterial and the live loader rejects it, measured);
      // metalness (not "metallic", also measured). While the layer is flat
      // this material binds no subset — harmless, and the materials list
      // shape stays constant for the gate.
      property PrincipledMaterial edgeMat: PrincipledMaterial {
        lighting: PrincipledMaterial.FragmentLighting
        roughness: 0.7
        metalness: 0.0
        cullMode: Material.BackFaceCulling
        alphaMode: root.layerOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
        alphaCutoff: 0.5
        baseColor: root.edgeColor
        opacity: root.layerOpacity
      }
      // Subset order of SlabMesh.qml: 0 = front, 1 = BACK, 2 = sides.
      materials: [layer.frontMat, layer.frontMat, layer.edgeMat]

      Connections {
        target: layer.win

        function onStackingOrderChanged() {
          layer.syncOrder();
        }

        // NO onFrameGeometryChanged here: the wrapper may or may not
        // expose that signal (and the stub cannot declare it inside a
        // ListModel-created object — measured: "Duplicate signal name"),
        // while every RESIZE that matters reaches the capture item anyway:
        // its width/height are bound to the row and the Connections below
        // re-arms the seam measurement from that change (a runtime no-op —
        // the formula path is pure binding, no imperative state).
      }

      // A resize re-arms the calibration (the item's size bindings follow
      // the row's width/height, window.h:143-164 NOTIFY frameGeometryChanged).
      Connections {
        target: thumbItem

        function onWidthChanged() {
          layer.scheduleMeasure();
        }

        function onHeightChanged() {
          layer.scheduleMeasure();
        }
      }

      onShowLayerChanged: {
        layer.syncOrder();
        layer.scheduleMeasure();
      }

      Component.onCompleted: {
        layer.syncOrder();
        layer.scheduleMeasure();
      }
      Component.onDestruction: root.forgetOrder(layer.trackedId)
    }
  }

  // --- gate accessors (scripts/check-root.py reads the live tree) --------
  readonly property int quadCount: quads.count
  function quadAt(i) {
    return quads.objectAt(i);
  }
  // The marker diagnostic family (clause (p)): dots and their dashes.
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
  // The face's effective thickness, live (the gate compares it against the
  // mirrored min(request, fitted/2) — clause (h)).
  readonly property real slabEffNow: root.layerSlabEff
  // Layers currently rendered as a real box on this face (all delegates of
  // an active face once the shared mesh exists and eff > 0).
  // Layers currently rendered as a real box on this face: SHOWN delegates
  // only (the dropped rows keep invisible quads and must never count).
  readonly property int boxLiveCount: {
    if (!(root.active && root.slabBox !== null && root.slabBox !== undefined && root.layerSlabEff > 0)) {
      return 0;
    }
    let n = 0;
    for (let i = 0; i < quads.count; ++i) {
      const quad = quads.objectAt(i);
      // Only CALIBRATED layers are boxes (pending/failed render flat).
      if (quad !== null && quad !== undefined && quad.boxActive) {
        n += 1;
      }
    }
    return n;
  }
  // The DebugOverlay's slab fields (line 2 of ScreenView.debugInfo reads
  // this through Cube.layerBoxSummary): the FIRST shown delegate carries the
  // numbers the user must see in the nested session — box size, grab size
  // (the same rect on the scripting class: A6), the frameGeometry provenance
  // and the EFFECTIVE thickness. "" when nothing layers.
  function slabDebugSummary() {
    if (!root.active) {
      return "";
    }
    for (let i = 0; i < quads.count; ++i) {
      const quad = quads.objectAt(i);
      if (quad !== null && quad !== undefined && quad.showLayer) {
        const b = quad.bboxState === "measured" || quad.bboxState === "off" ? quad.calibBox : null;
        const bb = b !== null && b !== undefined ? Math.round(b.x) + "," + Math.round(b.y) + " " + Math.round(b.w) + "x" + Math.round(b.h) : quad.bboxState;
        return "box=" + Math.round(quad.scale.x * 100) + "x" + Math.round(quad.scale.y * 100) + " grab=" + (quad.win !== null ? quad.win.width + "x" + quad.win.height : "?") + " item=" + Math.round(quad.itemSize.width) + "x" + Math.round(quad.itemSize.height) + " impl=" + Math.round(quad.implicitSize.width) + "x" + Math.round(quad.implicitSize.height) + " frame=" + quad.frameSource + " eff=" + root.layerSlabEff.toFixed(1) + " mesh=" + (root.slabBox !== null && root.slabBox !== undefined ? 1 : 0) + " bb=" + bb;
      }
    }
    return "layers eff=" + root.layerSlabEff.toFixed(1) + " mesh=" + (root.slabBox !== null && root.slabBox !== undefined ? 1 : 0);
  }
  // Material contract reads (live engine values, not the bindings): the
  // plate must stay Blend always and fade as plateOpacity x layerOpacity.
  readonly property string plateAlphaModeNow: plate.materials[0].alphaMode === PrincipledMaterial.Mask ? "mask" : plate.materials[0].alphaMode === PrincipledMaterial.Opaque ? "opaque" : plate.materials[0].alphaMode === PrincipledMaterial.Blend ? "blend" : "unknown"
  readonly property real plateOpacityNow: plate.materials[0].opacity
}
