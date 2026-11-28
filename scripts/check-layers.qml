import QtQuick
import QtQuick3D

// Directory of the real effect components: this harness instantiates the
// SAME Cube.qml that ScreenView.qml builds at runtime — and through it
// CubeFace, WindowLayers, SlabMesh (via Cube's Loader) and the face
// DesktopView — exactly like check-cylinder-wiring.qml, so a broken import,
// property name or binding fails THIS gate, not the cube. Nothing is
// rendered: the Python side (check-layers.py) validates the dumped object
// tree against an independent oracle (layers_contract.py + slab_contract.py).
import "../package/contents/ui" as UI
import "../package/contents/ui/constants.js" as Constants
import "../package/contents/ui/layerGeometry.js" as LayerGeo

// Scenario knobs arrive as context properties from check-layers.py:
//   stubDesktopCount   the stub VirtualDesktopModel size (shared harness)
//   stubLayering       the WindowLayering bool (raw kwinrc meaning)
//   stubGap / stubLod / stubPlate   the raw Int/Int/Double values — they
//     cross the gate UNRESOLVED on purpose: Cube must clamp them through
//     layerGeometry.js, and the Python oracle mirrors that resolution.
//   stubCurrentNumber  x11DesktopNumber of the fake current desktop
//     (drives Cube.currentFaceIndex and the LOD decision per face).
//   stubLayerRotation  the raw WindowLayerRotationOpacity Double (None =
//     never saved; the schema default 0.7 must answer through the
//     layerGeometry resolver).
//   stubRotating       simulates ScreenView's root.cubeMoving: the harness
//     then drives cube.layerOpacity through the EXACT runtime chain
//     (LayerGeo.rotationOpacity + Constants.faceOpacity(1, v, true)), the
//     same composition ScreenView.qml holds (ScreenView itself needs the
//     whole effect context, so the chain is mirrored here line for line;
//     the oracle re-derives it independently in Python).
//   stubFaceOpacity    the cube's face material opacity (default 1): the
//     parity clause reads the live FACE materials and expects them to
//     follow ONLY this value, never layerOpacity.
//   stubThickness      the raw WindowLayerThickness Int (None/undefined =
//     never saved: the schema default 24 must survive the whole chain — the
//     measured unset-key regression of the reverted attempt).
//   stubEdgeColor      the raw WindowLayerEdgeColor string (None = default;
//     garbage = the resolver must fall back to #141719).
//   stubNoFrameGeometry / stubNoShadow  the stub-window shape knobs (see
//     qml_check_harness: noframe scenario and the A6 frameless/maximized
//     case, frame == grab == visible).
Item {
  id: harness

  readonly property bool knobLayering: typeof stubLayering === "boolean" && stubLayering
  readonly property var rawGap: typeof stubGap === "number" ? stubGap : null
  readonly property var rawLod: typeof stubLod === "number" ? stubLod : null
  readonly property var rawPlate: typeof stubPlate === "number" ? stubPlate : null
  readonly property var rawLayerRotation: typeof stubLayerRotation === "number" ? stubLayerRotation : null
  readonly property bool knobRotating: typeof stubRotating === "boolean" && stubRotating
  readonly property real knobFaceOpacity: typeof stubFaceOpacity === "number" ? stubFaceOpacity : 1
  readonly property int rawCurrent: typeof stubCurrentNumber === "number" ? stubCurrentNumber : 0
  // undefined (key never set) must stay undefined on purpose: var, not
  // real, is the first-contact rule (the reverted attempt coerced it to 0).
  readonly property var rawThickness: typeof stubThickness === "number" ? stubThickness : (typeof stubThickness === "undefined" ? undefined : null)
  readonly property var rawEdgeColor: typeof stubEdgeColor === "string" ? stubEdgeColor : null
  readonly property bool knobNoShadow: typeof stubNoShadow === "boolean" && stubNoShadow
  readonly property bool knobBboxPending: typeof stubBboxPending === "boolean" && stubBboxPending
  readonly property bool knobBboxFail: typeof stubBboxFail === "boolean" && stubBboxFail

  // The CALIBRATION seam (ADR-028 second pivot). Offscreen the grabToImage
  // path is impossible by construction (no window; a Texture.sourceItem
  // belongs to QtQuick3D's single render control per item), so the gate
  // injects the bbox the stub PAINTS: the "visible" mode insets the opaque
  // body by the Breeze margins 20/10/40/35 inside the row rect, stubNoShadow
  // = the whole rect (A6). The oracle then validates the full chain —
  // injected measurement == stub's contentRect by construction, crop ==
  // measurement, box rect == measurement, twin == measurement — exactly the
  // end-to-end the runtime grab feeds (the runtime grab itself is proven
  // live in the nested session; its failure path is the stubBboxFail knob).
  readonly property var bboxProvider: function (quad) {
    if (harness.knobBboxPending) {
      return undefined;
    }
    if (harness.knobBboxFail) {
      return null;
    }
    if (quad.win === null || quad.win === undefined) {
      return null;
    }
    const w = quad.win.width;
    const h = quad.win.height;
    if (harness.knobNoShadow) {
      return { x: 0, y: 0, w: w, h: h };
    }
    return { x: 20, y: 10, w: w - 60, h: h - 45 };
  }
  // Re-arm every delegate's debounced measurement once the stub models have
  // settled (the initial onCompleted pass may predate the seam binding).
  function arm() {
    for (let i = 0; i < cube.faceCount; ++i) {
      const face = cube.faceNodeAt(i);
      if (face !== null && face !== undefined && face.windowLayers !== null && face.windowLayers !== undefined) {
        face.windowLayers.rearmMeasurement();
      }
    }
  }

  // The fake current desktop: a real QObject with the number Cube
  // compares (identity across model wrappers is not guaranteed; the
  // NUMBER is the contract, x11DesktopNumber, the same role the
  // VirtualDesktopModel stub fills).
  property var currentStub: null
  Component.onCompleted: {
    if (harness.rawCurrent > 0) {
      const obj = Qt.createQmlObject("import QtQuick; QtObject { property int x11DesktopNumber }", harness);
      obj.x11DesktopNumber = harness.rawCurrent;
      harness.currentStub = obj;
    }
  }

  // The runtime View3D is only needed here to host the headlight mirror.
  View3D {
    anchors.fill: parent
    visible: false
    PerspectiveCamera {
      id: probeCamera
      // MIRROR of the ScreenView headlight block (same Repeater3D gating):
      // model 0 must instantiate ZERO light nodes — the A5 "flag off, no
      // light" parity, measured live instead of argued. ScreenView itself
      // cannot be instantiated here (it needs the whole effect context), so
      // check-layers.py additionally greps the real file for the same
      // gate expression; a ScreenView edit that drops the gate fails there.
      Repeater3D {
        id: headlightProbe
        model: harness.knobLayering ? 1 : 0
        DirectionalLight {
          eulerRotation: Qt.vector3d(25, -35, 0)
          color: "#ffffff"
          brightness: 0.8
          castsShadow: false
        }
      }
    }
  }

  UI.Cube {
    id: cube
    // A small synthetic screen (1000x700): since the amendment the budget is
    // the FIXED cap (150 px) for every shape — polygon, sheet and drum alike
    // — so the gap-600 scenarios must land the outermost quad exactly on
    // cap + epsilon on the 3-face polygon AND on the 2-face sheet, which is
    // what clause (b) pins.
    faceSize: Qt.size(1000, 700)
    screenName: ""
    screenGeometry: Qt.rect(0, 0, 1000, 700)
    windowLayering: harness.knobLayering
    windowLayerGap: harness.rawGap
    windowLayerLodFaces: harness.rawLod
    windowLayerPlateOpacity: harness.rawPlate
    windowLayerThickness: harness.rawThickness
    windowLayerEdgeColor: harness.rawEdgeColor
    layerBboxProbe: harness.bboxProvider
    currentDesktop: harness.currentStub
    faceOpacity: harness.knobFaceOpacity
    // The runtime ScreenView chain, mirrored (see the knob comment): the
    // layerGeometry resolver clamps the raw key and Constants.faceOpacity
    // picks rest=1 vs the key by the moving signal. With the flag off this
    // binding still runs but reaches NOTHING visible (no quads, plate
    // hidden, face materials never read layerOpacity) — the parity clause
    // pins exactly that.
    layerOpacity: Constants.faceOpacity(1, LayerGeo.rotationOpacity(harness.rawLayerRotation), harness.knobRotating)
  }

  // The live tree, serialised for the Python oracle. The reads below also
  // register the binding dependencies (faceCount, revision, layeredIds...
  // every quad position), so the value stays current after the Repeater3D
  // settles.
  readonly property string dumpJson: buildDump()

  function buildDump() {
    const count = cube.faceCount;
    const currentIdx = cube.currentFaceIndex;
    // Enum -> name for the live quad materials (the face/plate enums are
    // already stringified by the components' own gate accessors).
    function modeName(m) {
      if (m === PrincipledMaterial.Mask) {
        return "mask";
      }
      if (m === PrincipledMaterial.Opaque) {
        return "opaque";
      }
      if (m === PrincipledMaterial.Blend) {
        return "blend";
      }
      return "unknown";
    }
    function lightName(l) {
      if (l === PrincipledMaterial.NoLighting) {
        return "none";
      }
      if (l === PrincipledMaterial.FragmentLighting) {
        return "fragment";
      }
      return "other";
    }
    function cullName(c) {
      if (c === Material.NoCulling) {
        return "none";
      }
      if (c === Material.BackFaceCulling) {
        return "backface";
      }
      if (c === Material.FrontFaceCulling) {
        return "frontface";
      }
      return "unknown";
    }
    const faces = [];
    for (let i = 0; i < count; ++i) {
      const face = cube.faceNodeAt(i);
      if (face === null || face === undefined) {
        continue;
      }
      const wl = face.windowLayers;
      const grabView = face.grab;
      const quads = [];
      const revision = wl.revision;
      for (let q = 0; q < wl.quadCount; ++q) {
        const quad = wl.quadAt(q);
        if (quad === null || quad === undefined) {
          continue;
        }
        // The crop MUST be identity (clause (i)): the thumbnail item is
        // sized to the frame rect and the real class maps the frame's
        // content onto it (windowthumbnailitem.cpp:407-428) — a position/
        // scale on the Texture would shrink the content again (the measured
        // regression of the reverted attempt).
        const tex = quad.materials[0].baseColorMap;
        quads.push({
          id: quad.win !== null ? String(quad.win.internalId) : null,
          order: quad.order,
          x: quad.position.x,
          y: quad.position.y,
          z: quad.position.z,
          visible: quad.visible,
          showLayer: quad.showLayer,
          pickable: quad.pickable,
          desktopOk: quad.desktop === face.desktop,
          alphaMode: modeName(quad.materials[0].alphaMode),
          alphaCutoff: quad.materials[0].alphaCutoff,
          materialOpacity: quad.materials[0].opacity,
          // --- slab reads (live engine values) ---
          sx: quad.scale.x,
          sy: quad.scale.y,
          sz: quad.scale.z,
          boxActive: quad.boxActive,
          slabEff: quad.slabEff,
          frameSource: quad.frameSource,
          winW: quad.win !== null ? quad.win.width : -1,
          winH: quad.win !== null ? quad.win.height : -1,
          sourceName: String(quad.source),
          hasGeometry: quad.geometry !== null && quad.geometry !== undefined,
          matCount: quad.materials.length,
          backSame: quad.materials[1] === quad.materials[0],
          frontCull: cullName(quad.materials[0].cullMode),
          frontLight: lightName(quad.materials[0].lighting),
          sidesCull: cullName(quad.materials[2].cullMode),
          sidesLight: lightName(quad.materials[2].lighting),
          sidesRoughness: quad.materials[2].roughness,
          sidesMetalness: quad.materials[2].metalness,
          sidesColor: String(quad.materials[2].baseColor),
          sidesAlphaMode: modeName(quad.materials[2].alphaMode),
          texPosU: tex.positionU,
          texScaleU: tex.scaleU,
          texPosV: tex.positionV,
          texScaleV: tex.scaleV,
          // Calibration state (clause (o)): the measured bbox in item px
          // or null (pending), the failed flag, the state string and the
          // measurement cost counter (never-per-frame).
          bbox: quad.bbox === null || quad.bbox === undefined ? null : { x: quad.bbox.x, y: quad.bbox.y, w: quad.bbox.w, h: quad.bbox.h },
          bboxFailed: quad.bboxFailed,
          bboxState: quad.bboxState,
          measureCalls: quad.measureCalls
        });
      }
      const grabs = [];
      for (let t = 0; t < grabView.thumbnailCount; ++t) {
        const thumb = grabView.thumbnailAt(t);
        if (thumb === null || thumb === undefined) {
          continue;
        }
        const win = thumb.srcWindow;
        grabs.push({
          id: win !== null && win !== undefined ? String(win.internalId) : null,
          wId: thumb.wId === null || thumb.wId === undefined ? null : String(thumb.wId),
          // The FLAT TWIN's rect (A1/A6), live: x/y come from the model row
          // even while the id is RELEASED for the hole; tw/th are the item's
          // OWN size (an attached thumbnail carries the frame as its
          // implicit size — updateImplicitSize, wti.cpp:400-406 — a released
          // one is 0x0 by the same class, that is the hole); fw/fh are the
          // scripting Window's frame rect (x/y/width/height == frameGeometry,
          // window.h:143-164). The oracle compares the box against the
          // frame rect and pins the attached item to it (A6).
          tx: thumb.x,
          ty: thumb.y,
          tw: thumb.width,
          th: thumb.height,
          fw: win !== null && win !== undefined ? win.width : -1,
          fh: win !== null && win !== undefined ? win.height : -1
        });
      }
      faces.push({
        index: i,
        desktopNumber: face.desktop !== null && face.desktop !== undefined ? face.desktop.x11DesktopNumber : -1,
        active: wl.active,
        revision: revision,
        maxRank: wl.maxRank,
        fittedGap: wl.fittedGap,
        layeredIds: Object.keys(wl.layeredIds),
        quads: quads,
        grabs: grabs,
        plateVisible: wl.plateVisibleNow,
        plateZ: wl.plateZNow,
        plateAlphaMode: wl.plateAlphaModeNow,
        plateOpacityLive: wl.plateOpacityNow,
        faceAlphaMode: face.faceMatModeNow,
        faceOpacityLive: face.faceMatOpacityNow,
        faceCutoffLive: face.faceMatCutoffNow,
        slabEffNow: wl.slabEffNow,
        boxLiveCount: wl.boxLiveCount
      });
    }
    return JSON.stringify({
      layering: cube.windowLayering,
      faceCount: count,
      currentFaceIndex: currentIdx,
      currentStubNumber: harness.rawCurrent,
      faceWidth: 1000,
      faceHeight: 700,
      gapRaw: harness.rawGap,
      lodRaw: harness.rawLod,
      plateRaw: harness.rawPlate,
      layerRotationRaw: harness.rawLayerRotation,
      thicknessRaw: harness.rawThickness,
      edgeColorRaw: harness.rawEdgeColor,
      rotating: harness.knobRotating,
      faceOpacityLive: cube.faceOpacity,
      layerOpacityLive: cube.layerOpacity,
      slabLoaderStatus: cube.slabLoaderStatus,
      slabLoaderError: cube.slabLoaderError,
      stubNoFrameGeometry: typeof stubNoFrameGeometry === "boolean" && stubNoFrameGeometry,
      stubNoShadow: harness.knobNoShadow,
      stubBboxPending: harness.knobBboxPending,
      stubBboxFail: harness.knobBboxFail,
      headlightCount: headlightProbe.count,
      slabSummary: cube.layerBoxSummary(),
      faces: faces
    });
  }
}
