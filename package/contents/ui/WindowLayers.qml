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
// visible rect once per size change — grabToImage of the capture item +
// the alpha bounding box (layerGeometry.alphaBBox, threshold justified on
// a measured QImage) — and applies it as BOTH the texture crop (measured
// UVs, front and back share the one Texture so the mirror survives) and
// the box rect (the canto hugs the body by the four sides, A2; the front
// covers exactly the content the flat twin shows at the same place and
// size, A1). States: pending -> flat (no rim, never a detached canto);
// full body == item (frameless/maximized) -> identity crop, box == item
// (A6); failed grab -> flat with a visible flag (never a silent OK). The
// measurement is one extra capture per RESIZE (debounced), never per
// frame; the face grab twin is untouched, the LOD still rules the live
// cost. The box CENTRES so its FRONT lands on the ladder (z =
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
  // clamped 0-300 by Cube (default 24 when the kwinrc key was never saved),
  // the resolved edge colour and the shared unit box Cube's Loader exposes
  // (null without QtQuick3D.Helpers -> every layer stays the flat quad). The
  // EFFECTIVE thickness is computed HERE because the clip is half the FITTED
  // step, and the fitted step is per face (maxRank). layerThickness is var,
  // not real: a typed property would coerce an unset raw to 0 and silently
  // flatten the slab (the measured unset-key bug of the reverted attempt) —
  // the resolver-is-the-first-contact rule again.
  property var layerThickness: LayerGeometry.THICKNESS_DEFAULT
  property color edgeColor: LayerGeometry.EDGE_COLOR_DEFAULT
  property Geometry slabBox: null
  // Test seam for the CALIBRATION source (ADR-028 second pivot): when set,
  // delegates call it instead of grabToImage (scripts/check-layers.qml
  // injects the stub's contentRect — the offscreen gate has no window and a
  // Texture.sourceItem belongs to QtQuick3D's render control, so the real
  // grab is verified at runtime / in the nested session, the STATE MACHINE
  // and its arithmetic are verified here). Null at runtime: real
  // grabToImage with the documented flat fallback.
  property var bboxProbe: null
  // Re-arm every shown delegate's debounced measurement (used by the gate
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
      // Conclusion pinned by ADR-028: THE VISIBLE RECT IS NEVER DERIVED, it
      // is MEASURED per layer (bbox state below); the row rect only anchors
      // the measurement (identity when it already covers it, A6).
      readonly property real localX: win !== null ? win.x - root.screenGeometry.x + win.width / 2 - root.faceSize.width / 2 : 0
      readonly property real localY: win !== null ? root.faceSize.height / 2 - (win.y - root.screenGeometry.y + win.height / 2) : 0
      // Diagnostic for the overlay and the gate: does the wrapper expose a
      // usable frameGeometry Q_PROPERTY at all? Pure provenance (the
      // geometry never branches on it — the MEASUREMENT decides); a wrapper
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
      // CALIBRATION state (ADR-028 second pivot 2026-11-28, EMPIRICAL): the
      // visible body of the window is MEASURED, never derived. bbox holds
      // the measured rect in ITEM px (y down, {x,y,w,h}); the states:
      //   pending  (first frames) -> the FLAT render (no rim at all), so a
      //            half-calibrated scene never shows a detached canto;
      //   measured -> crop + box follow the MEASURED rect (front/back share
      //            the one Texture and therefore the one crop, mirror kept);
      //   full     (frameless/maximized, A6) -> identity crop, box == item;
      //   failed   (no grab, empty result) -> FLAT fallback with a visible
      //            NOTE (bboxFailed exported; never a silent OK).
      // Re-measurement rides on size/frameGeometry changes with a short
      // debounce — one extra capture per RESIZE, never per frame (the LOD
      // keeps ruling the live cost, ADR-028 rule 3).
      property var bbox: null
      property bool bboxFailed: false
      property int measureCalls: 0
      readonly property bool bboxMeasured: bbox !== null && bbox !== undefined && !bboxFailed
      readonly property bool bboxFull: bboxMeasured && win !== null && LayerGeometry.bboxIsFull(bbox, win.width, win.height)
      readonly property bool bboxPending: slabEff > 0 && showLayer && !bboxMeasured && !bboxFailed
      readonly property string bboxState: bboxFailed ? "failed" : bboxMeasured ? (bboxFull ? "full" : "measured") : slabEff > 0 ? (showLayer ? "pending" : "off") : "idle"
      // The slab decision of THIS delegate: box only with real thickness,
      // the shared mesh loaded (Cube's Loader) AND a fresh measurement;
      // otherwise the exact flat quad of the amended model (source
      // "#Rectangle", NoCulling, z on the ladder). eff 0 is flat parity by
      // definition (A3); pending/failed are flat too (safe side).
      readonly property bool boxActive: root.slabBox !== null && root.slabBox !== undefined && layer.slabEff > 0 && layer.bboxMeasured
      readonly property var texUv: layer.boxActive && !layer.bboxFull && win !== null ? LayerGeometry.bboxToUv(bbox, win.width, win.height) : null
      readonly property var boxRect: layer.boxActive && win !== null ? LayerGeometry.bboxSceneRect(bbox, localX, localY, win.width, win.height) : null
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

      // Re-measure on SIZE changes only, debounced (calibration, not a
      // per-frame cost). The probe seam (root.bboxProbe) replaces the grab
      // in scripts/check-layers.qml — the offscreen gate has no window and
      // a Texture.sourceItem cannot be grabbed by a second render control
      // by design; the runtime path (KWin's real window) is verified in
      // the nested session and falls back visibly when it fails.
      function scheduleMeasure() {
        if (root.layerSlabEff <= 0 || !layer.showLayer) {
          return;
        }
        bboxDebounce.restart();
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
        if (root.bboxProbe !== null && root.bboxProbe !== undefined) {
          applyBox(root.bboxProbe(layer));
          return;
        }
        if (layer.win === null || !layer.showLayer) {
          return;
        }
        const size = LayerGeometry.bboxGrabSize(layer.win.width, layer.win.height);
        if (size === null) {
          layer.bboxFailed = true;
          return;
        }
        try {
          thumbItem.grabToImage(function (result) {
            if (result.success !== true) {
              layer.bboxFailed = true;
              return;
            }
            applyBox(LayerGeometry.alphaBBox(result.image, layer.win.width, layer.win.height));
          }, Qt.size(size.w, size.h));
        } catch (grabError) {
          // grabToImage is unavailable (no window / render-control clash):
          // the documented FLAT fallback with a visible flag, never silent.
          layer.bboxFailed = true;
        }
      }

      Timer {
        id: bboxDebounce
        interval: LayerGeometry.BBOX_DEBOUNCE_MS
        onTriggered: layer.measure()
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
      // of the last commits). The box spans the MEASURED body rect in face
      // units (1 unit = 1 px) x the EFFECTIVE thickness (the unit depth is
      // 100, so scale eff/100); a full (frameless) bbox gives the item rect
      // back, A6 identity. The flat quad's z scale stays 1 — unused.
      scale: Qt.vector3d(layer.boxActive && layer.boxRect !== null ? layer.boxRect.w / 100 : win !== null && win.width > 0 ? win.width / 100 : 1, layer.boxActive && layer.boxRect !== null ? layer.boxRect.h / 100 : win !== null && win.height > 0 ? win.height / 100 : 1, layer.boxActive ? layer.slabEff / 100 : 1)
      // Outwards (+z is the face normal), the whole stack floating: the
      // bottom sits one fitted step + epsilon off the face, the top window
      // is the outermost (exactly cap + epsilon when the stack overflows).
      // The epsilon inside layerDepthOut keeps every quad strictly in
      // front of the face plane even at gap 0. The box centres half a
      // thickness INBOARD of the ladder so its FRONT lands exactly ON the
      // ladder depth: the cap and the no-intersection guarantee are
      // measured at the front, never at the centre (A3). x/y follow the
      // measured rect (the canto hugs the visible body, A2); the flat path
      // keeps the item centre (parity).
      position: Qt.vector3d(layer.boxActive && layer.boxRect !== null ? layer.boxRect.x : localX, layer.boxActive && layer.boxRect !== null ? layer.boxRect.y : localY, layer.boxActive ? layerDepthOut - layer.slabEff / 2 : layerDepthOut)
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
          // The crop is the MEASURED bbox, normalised to this Texture's
          // coordinate transform (uv = position + meshUV * scale, origin
          // bottom-left: bboxToUv flips V). Identity (0/1) while pending,
          // failed or full (A6) — a never-derived, fixed-formula crop is
          // exactly the shrunk-content regression (clause (i), gate-checked
          // against the stub's contentRect by construction).
          positionU: layer.texUv !== null && layer.texUv !== undefined ? layer.texUv.u0 : 0
          scaleU: layer.texUv !== null && layer.texUv !== undefined ? layer.texUv.su : 1
          positionV: layer.texUv !== null && layer.texUv !== undefined ? layer.texUv.v0 : 0
          scaleV: layer.texUv !== null && layer.texUv !== undefined ? layer.texUv.sv : 1
          sourceItem: KWinComponents.WindowThumbnail {
            id: thumbItem
            // A dropped window (hidden while the delegate still exists,
            // e.g. it just became a dock) releases the capture too: the
            // null QUuid as the EMPTY STRING, never an integer 0.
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
        // re-arms the debounced measurement from that change.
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
        const b = quad.bbox;
        const bb = quad.bboxState === "measured" && b !== null && b !== undefined ? Math.round(b.x) + "," + Math.round(b.y) + " " + Math.round(b.w) + "x" + Math.round(b.h) : quad.bboxState;
        return "box=" + Math.round(quad.scale.x * 100) + "x" + Math.round(quad.scale.y * 100) + " grab=" + (quad.win !== null ? quad.win.width + "x" + quad.win.height : "?") + " frame=" + quad.frameSource + " eff=" + root.layerSlabEff.toFixed(1) + " mesh=" + (root.slabBox !== null && root.slabBox !== undefined ? 1 : 0) + " bb=" + bb;
      }
    }
    return "layers eff=" + root.layerSlabEff.toFixed(1) + " mesh=" + (root.slabBox !== null && root.slabBox !== undefined ? 1 : 0);
  }
  // Material contract reads (live engine values, not the bindings): the
  // plate must stay Blend always and fade as plateOpacity x layerOpacity.
  readonly property string plateAlphaModeNow: plate.materials[0].alphaMode === PrincipledMaterial.Mask ? "mask" : plate.materials[0].alphaMode === PrincipledMaterial.Opaque ? "opaque" : plate.materials[0].alphaMode === PrincipledMaterial.Blend ? "blend" : "unknown"
  readonly property real plateOpacityNow: plate.materials[0].opacity
}
