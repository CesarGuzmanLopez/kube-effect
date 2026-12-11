/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry
import "../../views/interior"
import "../floor"

// qmllint: delegates and mesh holders are concrete components at runtime;
// KWin effects are unbound by upstream design.
// qmllint disable missing-property unqualified

Node {
  id: cube

  // Linear face separation in px; negative overlaps (polygon only).
  property real faceDisplacement: Constants.DEFAULT_CUBE_FACE_DISPLACEMENT
  // Face material opacity; ScreenView animates it with the turn.
  property real faceOpacity: 1
  // Grab LOD (1, 0.5 or 0.25) by camera distance: only the grab texture
  // shrinks; face, quads and caps keep faceSize.
  property real grabScale: 1
  // Resolved upstream by Constants.shape: >= 3 desktops pick drum vs
  // polygon; below 3, three-slot drum vs flat sheet.
  property int shape: Constants.Shape.Polygon
  required property size faceSize
  // Screen identity passed to every DesktopView: delegates must not
  // resolve the target screen through dynamic scope.
  required property string screenName
  required property rect screenGeometry
  // One global WindowModel (whole workspace) feeds every face: the grab
  // filter (DesktopView) and the layer filter (WindowLayers) do the
  // desktop/screen selection themselves.
  property var windowModel: KWinComponents.WindowModel {}
  // Debug HUD only: ScreenView computes it while the HUD is on, so no
  // decomposition is paid otherwise.
  property real cameraYaw: 0
  // Slot floor: the drum below 3 desktops keeps three slots (empty ones
  // show the hull); tick, R and the HUD read this, never the raw count.
  readonly property int geometryCount: Math.max(3, faceRepeater.count)
  // Raw delegate count (0..2 mid-sync); faces never branch on it for LOD.
  readonly property int faceCount: faceRepeater.count
  // Cylinder intent at any count: gates the arc Loader and the turn range.
  readonly property bool isCylinder: shape === Constants.Shape.Cylinder
  // Flat sheet: Polygon below 3 desktops, or the fallback when Cylinder
  // has no mesh. 0 faces = empty group node.
  readonly property bool isSheet: faceRepeater.count < 3 && !cylinderActive
  // Slot tick: polygon 360/N, three-slot drum 120, fixed sheet values;
  // 360/count can never yield Infinity/NaN mid-sync.
  readonly property real angleTick: isSheet ? (faceRepeater.count === 2 ? 180 : 360) : 360 / geometryCount
  // Distant/zoom radius: drum R, sheet half a face, polygon apothem.
  // Branch order is the contract: cylinderActive FIRST, or faceDistance
  // and sheetGap form a binding loop when isSheet flips mid-evaluation.
  readonly property real viewRadius: cylinderActive ? cylinderRadius : isSheet ? 0.5 * faceSize.width : faceDistance
  // Half-separation of the sheet quads: 0.5 % of half a face, floor 1 (a
  // fixed 1 px Z-fights at 4K depth). Computed from faceSize, NOT from
  // viewRadius: that breaks the sheetGap/viewRadius/faceDistance cycle.
  readonly property real sheetGap: Math.max(1, 0.5 * faceSize.width * 0.005)
  // Linear surface separation g (also the empty drum wedges). Negatives
  // clamp to 0: the arc must measure exactly W or the texture compresses;
  // the polygon keeps negative overlap.
  readonly property real cylinderGap: Math.max(0, isFinite(faceDisplacement) ? faceDisplacement : 0)
  // R = N*(W + g)/2pi with N = geometryCount and the user gap included.
  readonly property real cylinderRadius: Constants.cylinderRadius(geometryCount, faceSize.width, cylinderGap)
  // Distance to the face plane: polygon apothem + displacement (can go
  // negative, see safeViewRadius), sheet = sheetGap, drum = R. Without a
  // mesh the polygon/sheet values match the fallback faces.
  readonly property real faceDistance: isSheet ? sheetGap : cylinderActive ? cylinderRadius : 0.5 * faceSize.width / Math.tan(angleTick * Math.PI / 360) + (LayerGeometry.finiteOr(faceDisplacement) !== null ? LayerGeometry.finiteOr(faceDisplacement) : Constants.DEFAULT_CUBE_FACE_DISPLACEMENT)
  // viewRadius pinned positive: a displacement below -apothem turns the
  // polygon apothem negative and would put the camera inside the solid.
  readonly property real safeViewRadius: Math.max(1, viewRadius)

  function desktopAt(azimuth) {
    if (cube.isSheet) {
      // sheetDesktopAt answers -1 for an invalid azimuth or a mid-sync
      // count: return null, which switchTo ignores.
      const index = Constants.sheetDesktopAt(azimuth, faceRepeater.count);
      if (index < 0) {
        return null;
      }
      const face = faceRepeater.objectAt(index);
      return face !== null && face !== undefined ? face.desktop : null;
    }
    let index = Math.round(azimuth / angleTick) % geometryCount;
    if (index < 0) {
      index += geometryCount;
    }
    // The delegate may not exist mid-sync: objectAt returns null and the
    // click handler must not dereference it.
    const face = faceRepeater.objectAt(index);
    return face !== null && face !== undefined ? face.desktop : null;
  }

  // Single source of face azimuths: sheet 0/180; drum and polygon follow
  // the tick grid (slot 1 of the 1-2 drum sits at 120).
  function faceAzimuth(index) {
    return cube.isSheet ? index * 180 : cube.angleTick * index;
  }

  function desktopAzimuth(desktop) {
    if (cube.isSheet) {
      // Two-sided sheet: face 1 at 180; one face (or none mid-sync) 0,
      // inside the ±80 clamp of the one-desktop sheet.
      const number = desktop !== null && desktop !== undefined ? desktop.x11DesktopNumber : 1;
      return cube.faceCount === 2 && number >= 2 ? 180 : 0;
    }
    // x11DesktopNumber is a role name: under Wayland it is the desktop
    // number 1..N. null mid-sync answers face 0; the camera re-aims on resync.
    const number = desktop !== null && desktop !== undefined ? desktop.x11DesktopNumber : 1;
    return cube.angleTick * (number - 1);
  }

  // One ProceduralMesh shared by all arcs (they differ only by placement);
  // the Loader keeps the Helpers import out of compile-time deps and a
  // missing module degrades to the flat fallback. Rebuilds only on (W, H, R).
  property bool arcWarned: false
  Loader {
    id: arcMeshLoader
    active: cube.isCylinder
    source: "CylinderArcMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !cube.arcWarned) {
        cube.arcWarned = true;
        console.warn("kube-effect: cylinder arc mesh unavailable (QtQuick3D.Helpers missing?); the drum falls back to faces");
      }
    }
    onLoaded: {
      // Bind, not assign: KCM/resize can change (W, H, R) while open.
      item.faceWidth = Qt.binding(() => cube.faceSize.width);
      item.faceHeight = Qt.binding(() => cube.faceSize.height);
      item.radius = Qt.binding(() => cube.cylinderRadius);
    }
  }
  // Loader.Ready can still hand a transient null item: only a ready
  // holder means a real mesh.
  readonly property Geometry cylinderMesh: arcMeshLoader.status === Loader.Ready && arcMeshLoader.item !== null && arcMeshLoader.item !== undefined ? arcMeshLoader.item.mesh : null
  // Drum in effect = asked AND mesh exists (three-slot at 1-2 desktops).
  // Without mesh the flat sheet/polygon values and rectangles return.
  readonly property bool cylinderActive: isCylinder && cylinderMesh !== null
  // Caps live in CapsPair.qml; the aliases keep the raw ScreenView wiring.
  // The pair only reads this node's geometry, never writes it.
  property alias capTop: capsPair.capTop
  property alias capBottom: capsPair.capBottom
  // Independent caps: raw per-side values; CapsPair resolves them per cap.
  property alias capTopContent: capsPair.capTopContent
  property alias capBottomContent: capsPair.capBottomContent
  property alias capTopColor: capsPair.capTopColor
  property alias capBottomColor: capsPair.capBottomColor
  property alias capTopColor2: capsPair.capTopColor2
  property alias capBottomColor2: capsPair.capBottomColor2
  property alias capTopGradientType: capsPair.capTopGradientType
  property alias capBottomGradientType: capsPair.capBottomGradientType
  property alias capTopGradientStop: capsPair.capTopGradientStop
  property alias capBottomGradientStop: capsPair.capBottomGradientStop
  property alias capTopImage: capsPair.capTopImage
  property alias capBottomImage: capsPair.capBottomImage
  property alias capTopImageFit: capsPair.capTopImageFit
  property alias capBottomImageFit: capsPair.capBottomImageFit
  property alias capTopOpacity: capsPair.capTopOpacity
  property alias capBottomOpacity: capsPair.capBottomOpacity
  CapsPair {
    id: capsPair
    solid: cube
  }
  // Interior raw config values arrive via aliases and Interior.qml
  // resolves them; the block only reads the geometry, never feeds it.
  // This quaternion is the live camera rotation (ScreenView binds it).
  property quaternion interiorCameraRotation: Qt.quaternion(1, 0, 0, 0)
  // Live camera height (px), bound by ScreenView: the floor hides itself
  // while the orbit dips below its plane.
  property real floorCameraY: 0
  property alias interiorSource: interiorBlock.sourceRaw
  property alias interiorModelFile: interiorBlock.modelFile
  property alias interiorModelExample: interiorBlock.modelExampleRaw
  property alias interiorModelScale: interiorBlock.modelScaleRaw
  property alias interiorModelClip: interiorBlock.modelClipRaw
  property alias interiorImage: interiorBlock.image
  property alias interiorObject: interiorBlock.objectRaw
  property alias interiorFrame: interiorBlock.frameRaw
  property alias interiorAnchorX: interiorBlock.anchorXRaw
  property alias interiorAnchorY: interiorBlock.anchorYRaw
  property alias interiorOffsetX: interiorBlock.offsetXRaw
  property alias interiorOffsetY: interiorBlock.offsetYRaw
  property alias interiorOffsetXUnits: interiorBlock.offsetXUnitsRaw
  property alias interiorOffsetYUnits: interiorBlock.offsetYUnitsRaw
  property alias interiorImageFacing: interiorBlock.facingRaw
  property alias interiorSide: interiorBlock.sideRaw
  property alias interiorSpin: interiorBlock.spin
  property alias interiorColor: interiorBlock.colorRaw
  property alias interiorLightYaw: interiorBlock.lightYawRaw
  property alias interiorLightPitch: interiorBlock.lightPitchRaw
  // Atlantis aquarium raw values (resolved inside Interior.qml).
  property alias interiorLowQuality: interiorBlock.lowQualityRaw
  readonly property bool lowQualityResolved: interiorBlock.lowQuality
  property alias interiorAtlantisFishOn: interiorBlock.atlantisFishOnRaw
  property alias interiorAtlantisFishCount: interiorBlock.atlantisFishCountRaw
  property alias interiorAtlantisFishSize: interiorBlock.atlantisFishSizeRaw
  property alias interiorAtlantisFishSpeed: interiorBlock.atlantisFishSpeedRaw
  property alias interiorAtlantisWaterOn: interiorBlock.atlantisWaterOnRaw
  property alias interiorAtlantisWaterLevel: interiorBlock.atlantisWaterLevelRaw
  property alias interiorAtlantisWaterOpacity: interiorBlock.atlantisWaterOpacityRaw
  property alias interiorAtlantisSeabedOn: interiorBlock.atlantisSeabedOnRaw
  property alias interiorAtlantisBubblesOn: interiorBlock.atlantisBubblesOnRaw
  property alias interiorAtlantisSeed: interiorBlock.atlantisSeedRaw
  property alias interiorAtlantisWaveAmplitude: interiorBlock.atlantisWaveAmplitudeRaw
  property alias interiorAtlantisWaveSpeed: interiorBlock.atlantisWaveSpeedRaw
  property alias interiorAtlantisWaterQuality: interiorBlock.atlantisWaterQualityRaw
  property alias interiorAtlantisBreachOn: interiorBlock.atlantisBreachOnRaw
  property alias interiorAtlantisBreachRate: interiorBlock.atlantisBreachRateRaw
  // Christmas snow globe raw values (resolved inside Interior.qml).
  property alias interiorChristmasTrees: interiorBlock.christmasTreesRaw
  property alias interiorChristmasGifts: interiorBlock.christmasGiftsRaw
  property alias interiorChristmasSnow: interiorBlock.christmasSnowRaw
  property alias interiorChristmasSnowman: interiorBlock.christmasSnowmanRaw
  property alias interiorChristmasSanta: interiorBlock.christmasSantaRaw
  property alias interiorChristmasLights: interiorBlock.christmasLightsRaw
  property alias interiorChristmasGround: interiorBlock.christmasGroundRaw
  property alias interiorChristmasSeed: interiorBlock.christmasSeedRaw
  property alias interiorChristmasLightMode: interiorBlock.christmasLightModeRaw
  // Screen gate for the interior clocks (ScreenView.drawOnThisScreen).
  property bool drawOnThisScreen: true
  property alias interiorScreenVisible: interiorBlock.screenVisible
  property alias interiorSceneActive: interiorBlock.sceneActive
  property alias interiorOpenSettled: interiorBlock.openSettled
  property alias interiorViewRatio: interiorBlock.viewRatio
  property alias interiorDebugDump: interiorBlock.debugDump
  // Fast-spin disturbance from ScreenView: forwarded to the one Interior.
  property alias interiorDisturbance: interiorBlock.disturbance
  readonly property string interiorSummary: interiorBlock.summary
  // Debug HUD lines: aquarium sample and active model summary.
  readonly property string debugAquariumText: interiorBlock.debugAquariumText
  readonly property string debugModelText: interiorBlock.modelLoaderItem !== null && interiorBlock.debugDump ? interiorBlock.modelLoaderItem.debugSummary : ""
  Interior {
    id: interiorBlock
    solid: cube
  }
  // Floor: raw values via aliases; Floor.qml resolves them on first
  // contact and only reads faceSize. The reflection lives in FloorMirror.
  property alias floorEnabled: floorBlock.floorOn
  property alias floorDistance: floorBlock.distanceRaw
  property alias floorSize: floorBlock.sizeRaw
  property alias floorColor: floorBlock.colorRaw
  property alias floorIOR: floorBlock.iorRaw
  property alias floorOpacity: floorBlock.opacityRaw
  // Reflection selectors (resolved in ScreenView): what the mirror copies
  // besides the hull.
  property alias mirrorReflecting: floorMirror.reflecting
  property alias mirrorYaw: floorMirror.mirrorYaw
  property alias floorReflectWindows: floorMirror.reflectWindows
  property alias floorReflectInterior: floorMirror.reflectInterior
  Floor {
    id: floorBlock
    solid: cube
  }
  // Mirror feed: FloorMirror reads each face live through faceNodeAt and
  // the SHARED grab Texture (one capture, two consumers). Hull and caps
  // always reflect; the two flags gate the window-quad and interior copies.
  FloorMirror {
    id: floorMirror
    facesSource: cube
    capsSource: capsPair
    interiorSource: interiorBlock
    mirrorOn: floorBlock.visible
    // Hidden outputs build no mirror subtree: no reflection cost on a
    // screen that does not paint.
    screenGate: cube.drawOnThisScreen
    planeY: floorBlock.planeY
    strength: floorBlock.strength
  }
  // NoCulling: the inner wall shows through the face gaps. Overlap is
  // paint order (centroids + alphaMode), never culling.
  readonly property int faceCullMode: Material.NoCulling

  // Each window becomes a flat quad pushed outwards by stacking rank; the
  // face grab releases exactly those ids (a plate at z=-2 veils the holes).
  // Resolved via layerGeometry.js; nothing here feeds the geometry radii.
  property bool windowLayering: false
  property int windowLayerGap: LayerGeometry.GAP_DEFAULT
  property int windowLayerLodFaces: LayerGeometry.LOD_FACES_DEFAULT
  property real windowLayerPlateOpacity: LayerGeometry.PLATE_OPACITY_DEFAULT
  // Shadow band 0-120 px carried by the capture. Raw here, resolved below.
  property var windowLayerShadow: LayerGeometry.SHADOW_DEFAULT
  readonly property real windowLayerShadowResolved: LayerGeometry.shadowUnits(cube.windowLayerShadow)
  // Calibration seam: null at runtime; a test stub injects a contentRect
  // so the measurement state machine runs offscreen (no live window).
  property var layerBboxProbe: null
  // Effective pile opacity, animated in ScreenView like faceOpacity.
  property real layerOpacity: 1
  // Aimed desktop, for the LOD distance. Compare by desktop NUMBER, not
  // wrapper identity: different APIs hand out different wrapper objects.
  property var currentDesktop: null
  readonly property real layerGapResolved: LayerGeometry.gapUnits(cube.windowLayerGap)
  readonly property int layerLodResolved: LayerGeometry.lodFaces(cube.windowLayerLodFaces)
  readonly property real layerPlateResolved: LayerGeometry.plateOpacity(cube.windowLayerPlateOpacity)
  // Face index of the current desktop; -1 mid-sync (LOD keeps all flat).
  readonly property int currentFaceIndex: {
    const current = cube.currentDesktop;
    const count = faceRepeater.count;
    if (current === null || current === undefined) {
      return -1;
    }
    const number = current.x11DesktopNumber;
    for (let i = 0; i < count; ++i) {
      const node = faceRepeater.objectAt(i);
      if (node !== null && node !== undefined && node.desktop !== null && node.desktop !== undefined && node.desktop.x11DesktopNumber === number) {
        return i;
      }
    }
    return -1;
  }
  // Per-face LOD flag: a cost budget (each quad costs a capture per
  // frame), never an ordering rule.
  function layerFaceActive(index) {
    if (!cube.windowLayering) {
      return false;
    }
    // Past ~5 radii the quads are a handful of pixels: cut this extra
    // capture pass. Faces, caps and hull are the content and never reduce.
    if (cube.interiorViewRatio > 5) {
      return false;
    }
    return LayerGeometry.layerWithinLod(index, cube.currentFaceIndex, cube.faceCount, cube.layerLodResolved);
  }
  // CubeFace node of one index (null mid-sync); the mirror and the layer
  // logic read live quads/grabs through it.
  function faceNodeAt(index) {
    return faceRepeater.objectAt(index);
  }
  // Debug HUD layers field: live numbers of the current face's first
  // shown layer.
  function layerBoxSummary() {
    if (!cube.windowLayering) {
      return "off";
    }
    const index = cube.currentFaceIndex >= 0 ? cube.currentFaceIndex : 0;
    const face = faceNodeAt(index);
    const wl = face !== null && face !== undefined ? face.windowLayers : null;
    if (wl === null || wl === undefined) {
      return "pending";
    }
    const summary = wl.layerDebugSummary();
    return summary === "" ? "idle" : summary;
  }

  Repeater3D {
    id: faceRepeater
    model: KWinComponents.VirtualDesktopModel {}
    delegate: CubeFace {
      faceSize: cube.faceSize
      faceOpacity: cube.faceOpacity
      grabScale: cube.grabScale
      screenName: cube.screenName
      screenGeometry: cube.screenGeometry
      windowModel: cube.windowModel
      // Arc mesh while the drum is active; null = flat rectangle.
      cylinderMesh: cube.cylinderMesh
      // NoCulling always: overlap is paint-order, not culling.
      cullMode: cube.faceCullMode
      // Every face always renders: the inner wall shows through the gaps.
      // The arc mesh is already in face units; the scale
      // lives on the face Model inside CubeFace so quads inherit it once.
      faceScale: cube.cylinderActive ? Qt.vector3d(1, 1, 1) : Qt.vector3d(faceSize.width / 100, faceSize.height / 100, 1)
      // Window layers: LOD decision + resolved numbers, forwarded untouched.
      layersActive: cube.layerFaceActive(index)
      layerGap: cube.layerGapResolved
      layerPlateOpacity: cube.layerPlateResolved
      layerOpacity: cube.layerOpacity
      layerShadow: cube.windowLayerShadowResolved
      layerBboxProbe: cube.layerBboxProbe
      // Sheet: faces at +/-sheetGap (no Z-fight), the first facing the
      // resting camera. Slots: angleTick * index with the 3-slot floor
      // (1-2 desktops at 0/120).
      eulerRotation.y: cube.faceAzimuth(index)
      position: {
        if (cube.isSheet) {
          return Qt.vector3d(0, 0, index === 0 ? cube.sheetGap : -cube.sheetGap);
        }
        // One placement rule for every solid: the node sits faceDistance
        // along its azimuth. The arc generates around the node (axis at
        // -R), so each face gets a distinct world sort centroid.
        const transform = Qt.matrix4x4();
        transform.rotate(cube.angleTick * index, Qt.vector3d(0, 1, 0));
        return transform.times(Qt.vector3d(0, 0, cube.faceDistance));
      }
    }
  }
}
