/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "constants.js" as Constants
import "layerGeometry.js" as LayerGeometry

// qmllint: Repeater3D/Loader delegates and mesh holders are concrete
// components at runtime; their base types hide the members, and delegates
// read cube.*/effect.* through the creation context (KWin effects are
// unbound by upstream design: no pragma ComponentBehavior in kwin's QML).
// qmllint disable missing-property unqualified

Node {
  id: cube

  // Schema default 0: faces glued together (virgin-cube parity).
  property real faceDisplacement: Constants.DEFAULT_CUBE_FACE_DISPLACEMENT
  // Face material opacity; ScreenView animates it with the turn.
  property real faceOpacity: 1
  // Solid shape, resolved upstream by Constants.shape: >= 3 desktops
  // drum vs polygon; below 3 three-slot drum (Cylinder, empty slots show
  // the hull) vs flat sheet (Polygon).
  property int shape: Constants.Shape.Polygon
  required property size faceSize
  // Screen identity passed to every DesktopView: no dynamic-scope
  // lookup of ScreenView.targetScreen from inside the face delegates.
  required property string screenName
  required property rect screenGeometry
  // ONE global window list shared by every face's grab filter (DesktopView) and
  // layer filter (WindowLayers): WindowModel is the whole-workspace model (roles
  // window/output/desktop/activity), not per-face, so the filters do the desktop/
  // screen selection and one instance feeds all faces instead of two per face.
  property var windowModel: KWinComponents.WindowModel {}
  // Only the debug overlay reads it; ScreenView feeds it from a single
  // toEulerAngles computed only while DebugOverlay is on (the
  // gradient-yaw pattern), so no decomposition is paid while it is off.
  property real cameraYaw: 0
  // Slot-count floor: the drum below 3 desktops keeps THREE slots (empty
  // ones show the hull), so tick/R/overlay read this, never
  // the raw count; the clamp also keeps a mid-sync 0 finite.
  readonly property int geometryCount: Math.max(3, faceRepeater.count)
  // Raw delegate count; can be 0..2
  // mid-sync. Faces never branch on it for LOD.
  readonly property int faceCount: faceRepeater.count
  // Cylinder intent at any count: gates the arc Loader, the overlay and
  // the open turn range; below 3 desktops the drum has three slots.
  readonly property bool isCylinder: shape === Constants.Shape.Cylinder
  // Flat sheet: Polygon below 3 desktops, and the fallback when
  // Cylinder has no mesh (Helpers missing). 0 faces = empty group node.
  readonly property bool isSheet: faceRepeater.count < 3 && !cylinderActive
  // Slot tick: polygon 360/N; three-slot drum 120 (faces in slots
  // 0..count-1, arrows cycle the REAL faces); fixed sheet values
  // so 360/count can never yield Infinity/NaN.
  readonly property real angleTick: isSheet ? (faceRepeater.count === 2 ? 180 : 360) : 360 / geometryCount
  // Radius for the distant state and the zoom clamps: drum R, sheet half a
  // face, polygon the apothem. BRANCH ORDER IS THE CONTRACT:
  // cylinderActive FIRST — reading faceDistance while cylinderActive is
  // true makes viewRadius -> faceDistance -> sheetGap -> viewRadius cyclic
  // on a mid-evaluation isSheet flip (the arc Loader is synchronous), and
  // Qt freezes viewRadius at sheetGap ('Binding loop detected').
  readonly property real viewRadius: cylinderActive ? cylinderRadius : isSheet ? 0.5 * faceSize.width : faceDistance
  // Half-separation of the sheet quads: 0.5 % of viewRadius, floor 1 (a
  // fixed 1 px Z-fights on 4K with a 24-bit depth buffer at ~15k radius).
  // Acyclic in every branch: the sheet's viewRadius never reads
  // faceDistance.
  readonly property real sheetGap: Math.max(1, viewRadius * 0.005)
  // Cylinder gap = LINEAR surface separation g (also the empty wedges of
  // the three-slot drum). Negatives clamp to 0: the arc must measure
  // exactly W or the texture compresses (isometry); the polygon keeps
  // negative overlap.
  readonly property real cylinderGap: Math.max(0, isFinite(faceDisplacement) ? faceDisplacement : 0)
  // R = N*(W + g)/2pi, N = geometryCount (three slots at 1-2 desktops),
  // the user gap included; cylinderRadius also clamps.
  readonly property real cylinderRadius: Constants.cylinderRadius(geometryCount, faceSize.width, cylinderGap)
  // Distance to the face plane: polygon apothem + displacement (can go
  // NEGATIVE, see safeViewRadius); sheet = sheetGap so the close state
  // fills the screen off the real quad; drum = R. Without mesh
  // the polygon/sheet values return, matching the fallback faces.
  readonly property real faceDistance: isSheet ? sheetGap : cylinderActive ? cylinderRadius : 0.5 * faceSize.width / Math.tan(angleTick * Math.PI / 360) + faceDisplacement
  // viewRadius is pinned positive: CubeFaceDisplacement < -apothem flips
  // the polygon apothem negative (config range -500..500), which would
  // feed negative minRadius/maxRadius to the wheel and a negative distant
  // radius — the camera inside the solid, the cube invisible.
  readonly property real safeViewRadius: Math.max(1, viewRadius)

  function desktopAt(azimuth) {
    if (cube.isSheet) {
      // sheetDesktopAt answers -1 for a non-finite azimuth or a count
      // that cannot be a face index (0 mid-sync): hand back null, which
      // ScreenView.switchTo already ignores.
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
    // The delegate may not exist yet (model mid-sync): objectAt returns
    // null, and dereferencing it would throw inside the click handler.
    const face = faceRepeater.objectAt(index);
    return face !== null && face !== undefined ? face.desktop : null;
  }

  // THE source of face azimuths (delegate placement, arrowAzimuth,
  // desktopAzimuth): sheet 0/180; drum and polygon the tick grid
  // (slot 1 of the 1-2 drum sits at 120 via angleTick).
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
    // x11DesktopNumber is the role NAME of KWin's desktop model; under
    // Wayland it is the desktop number 1..N (not an X11 path). null mid-sync
    // answers face 0 (the sheet branch pattern); the camera re-aims on resync.
    const number = desktop !== null && desktop !== undefined ? desktop.x11DesktopNumber : 1;
    return cube.angleTick * (number - 1);
  }

  // ONE ProceduralMesh shared by all arcs: they differ only by
  // position/eulerRotation.y. Loader source URL keeps the Helpers import
  // out of compile-time deps; the mesh lives in the holder Item
  // and is read via item.mesh. active = isCylinder at ANY count; missing
  // module → Error, null mesh, flat fallback. Rebuilds only on (W, H, R).
  Loader {
    id: arcMeshLoader
    active: cube.isCylinder
    source: "CylinderArcMesh.qml"
    onLoaded: {
      // Bind, not assign: KCM/resize can change (W, H, R) while open.
      item.faceWidth = Qt.binding(() => cube.faceSize.width);
      item.faceHeight = Qt.binding(() => cube.faceSize.height);
      item.radius = Qt.binding(() => cube.cylinderRadius);
    }
  }
  // Loader.Ready can still hand a transient null item (guard):
  // only a ready holder means a real mesh.
  readonly property Geometry cylinderMesh: arcMeshLoader.status === Loader.Ready && arcMeshLoader.item !== null && arcMeshLoader.item !== undefined ? arcMeshLoader.item.mesh : null
  // Drum in effect = asked AND mesh exists (three-slot at 1-2 desktops).
  // Without mesh the flat sheet/polygon values and rectangles return.
  readonly property bool cylinderActive: isCylinder && cylinderMesh !== null
  // Caps live in CapsPair.qml (mesh Loader + two Cap + per-cap image
  // warnings). Aliases keep the raw ScreenView wiring; the pair only READS
  // this node's geometry, never writes it.
  property alias capTop: capsPair.capTop
  property alias capBottom: capsPair.capBottom
  property alias debugOverlay: capsPair.debugOverlay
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
  // Interior (file + presets/image/positioning): RAW config
  // values via aliases; Interior.qml resolves every
  // enum/range/source. The block only READS faceSize/faceDistance/
  // cylinderRadius/sheetGap and never feeds them (loop guard).
  // interiorCameraRotation is the live camera quaternion (ScreenView binds
  // it): the View frame rides it and a Billboard image faces it.
  property quaternion interiorCameraRotation: Qt.quaternion(1, 0, 0, 0)
  // Live camera height (px): the floor hides itself while the orbit dips
  // below its plane (Floor.qml visibility condition); ScreenView binds
  // camera.position.y.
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
  // Screen gate for the interior clocks (ScreenView.drawOnThisScreen).
  property bool drawOnThisScreen: true
  property alias interiorScreenVisible: interiorBlock.screenVisible
  property alias interiorSceneActive: interiorBlock.sceneActive
  property alias interiorViewRatio: interiorBlock.viewRatio
  property alias interiorDebugDump: interiorBlock.debugDump
  readonly property string interiorSummary: interiorBlock.summary
  Interior {
    id: interiorBlock
    solid: cube
  }
  // Floor: the glossy plane itself is core QtQuick3D and always
  // paints while Floor is on; the reflection geometry lives in
  // FloorMirror (below). RAW values via aliases; the resolvers are the
  // first contact (Floor.qml). Only READS faceSize.
  property alias floorEnabled: floorBlock.floorOn
  property alias floorDistance: floorBlock.distanceRaw
  property alias floorSize: floorBlock.sizeRaw
  property alias floorColor: floorBlock.colorRaw
  property alias floorIOR: floorBlock.iorRaw
  property alias floorOpacity: floorBlock.opacityRaw
  // Reflection selectors (resolved in ScreenView): what the mirror copies
  // besides the hull. Aliases to FloorMirror, the floorEnabled pattern.
  property alias mirrorReflecting: floorMirror.reflecting
  property alias mirrorYaw: floorMirror.mirrorYaw
  property alias floorReflectWindows: floorMirror.reflectWindows
  property alias floorReflectInterior: floorMirror.reflectInterior
  Floor {
    id: floorBlock
    solid: cube
  }
  // Mirror feed: FloorMirror binds each face LIVE through faceNodeAt(index)
  // (placement + the face Model's source/geometry/scale + the SHARED grab
  // Texture, one capture two consumers). Its Repeater3D model is faceCount
  // while the floor shows and 0 otherwise, so resize/KCM updates the
  // reflection in place — no array rebuild, no Model/material recreation.
  // The hull and the caps always reflect (capsSource: the pair's shared
  // mesh + resolved values); floorReflectWindows/floorReflectInterior gate
  // the window-quad and interior copies (shared captures, mirror-only Blend
  // materials, zero extra grabs).
  FloorMirror {
    id: floorMirror
    facesSource: cube
    capsSource: capsPair
    interiorSource: interiorBlock
    mirrorOn: floorBlock.visible
    planeY: floorBlock.planeY
    strength: floorBlock.strength
  }
  // NoCulling ALWAYS: the mirrored inner wall through the
  // gaps IS the virgin cube look. Overlap is a PAINT-ORDER problem: per-face
  // sort centroids + alphaMode (Mask at rest writes depth, Blend while
  // turning sorts back-to-front). Culling stays out of it.
  readonly property int faceCullMode: Material.NoCulling

  // Window layers: each window becomes a quad pushed
  // OUTWARDS by stacking rank; the face grab releases exactly those ids
  // (holes stay, plate at z=-2 veils them). Off by default: zero extra
  // nodes. Raw kwinrc values resolved here via layerGeometry.js; none
  // feeds faceDistance/viewRadius/sheetGap (only faceCount/currentFaceIndex
  // for the LOD), so no binding loop. Depth budget = fixed cap for
  // every shape. WindowLayerRotationOpacity arrives ANIMATED as
  // layerOpacity (ScreenView: rotationOpacity + faceOpacity machinery).
  property bool windowLayering: false
  // The diagnostic marker (WindowLayerMarker): forwarded to every face;
  // with false the marker's Repeater3D has model 0 (zero nodes).
  property bool windowLayerMarker: false
  // The rim inset forwarded to every face: mode (0 px / 1 percent) and the
  // percent value; raw here, resolved in WindowLayers through layerGeometry.
  property var windowLayerRimMode: LayerGeometry.RIM_MODE_PIXELS
  property var windowLayerRimPercent: LayerGeometry.RIM_PERCENT_DEFAULT
  property int windowLayerGap: LayerGeometry.GAP_DEFAULT
  property int windowLayerLodFaces: LayerGeometry.LOD_FACES_DEFAULT
  property real windowLayerPlateOpacity: LayerGeometry.PLATE_OPACITY_DEFAULT
  // Slab raw values: var, not real — a real property coerces an
  // unsaved null to 0. thicknessUnits clamps 0-300 (default 0); edgeColor
  // only 3/6-digit hex else #141719. Effective thickness is per face
  // (WindowLayers).
  property var windowLayerThickness: LayerGeometry.THICKNESS_DEFAULT
  property var windowLayerEdgeColor: LayerGeometry.EDGE_COLOR_DEFAULT
  // WindowLayerShadow (Int 0-120 px, default 0): the band the capture
  // carries around the window inside the thumbnail item. Raw here, resolved
  // below, forwarded resolved (the resolver-is-the-first-contact rule).
  property var windowLayerShadow: LayerGeometry.SHADOW_DEFAULT
  readonly property real windowLayerThicknessResolved: LayerGeometry.thicknessUnits(cube.windowLayerThickness)
  readonly property string windowLayerEdgeResolved: LayerGeometry.edgeColor(cube.windowLayerEdgeColor)
  readonly property real windowLayerShadowResolved: LayerGeometry.shadowUnits(cube.windowLayerShadow)
  // Test seam for the CALIBRATION source: null at
  // runtime (delegates grab the real capture); a stub contentRect
  // exercises the measurement STATE MACHINE and its arithmetic
  // offscreen (grabToImage belongs to the render control of a live
  // window — impossible without one).
  property var layerBboxProbe: null
  // The effective opacity of the pile, animated in ScreenView exactly like
  // faceOpacity (rest 1, rotation WindowLayerRotationOpacity).
  property real layerOpacity: 1
  // The desktop the camera is aimed at (ScreenView's currentDesktop), for
  // the LOD distance. Compared by desktop NUMBER, not by wrapper identity:
  // the model rows and the workspace current-desktop query may hand out
  // different wrapper objects around the same desktop.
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
  // Per-face: flag AND LOD index distance (0 = all). A COST budget, never
  // an ordering rule: a quad costs a capture per frame.
  function layerFaceActive(index) {
    if (!cube.windowLayering) {
      return false;
    }
    return LayerGeometry.layerWithinLod(index, cube.currentFaceIndex, cube.faceCount, cube.layerLodResolved);
  }
  // CubeFace node of one index (null mid-sync); the layering logic reads
  // live quads/grabs through it.
  function faceNodeAt(index) {
    return faceRepeater.objectAt(index);
  }
  // ONE shared unit box for every slab: per-window size and
  // thickness ride on the Model scale. Loader source URL isolates the
  // Helpers import: without it only this Loader errors (one
  // warn), slabMesh null, layers stay flat #Rectangle.
  // Live camera yaw (ScreenView binds it only while layers exist): the
  // slab sides fade with cos(faceAzimuth - yaw) so no bare dark side
  // floats over a neighbouring face.
  property real cameraYawLive: 0
  Loader {
    id: slabMeshLoader
    // Holder serves slab AND diagnostic dashes; without Helpers both
    // degrade (one warn).
    active: cube.windowLayering && (cube.windowLayerThicknessResolved > 0 || cube.windowLayerMarker)
    source: "SlabMesh.qml"
  }
  readonly property Geometry slabMesh: slabMeshLoader.status === Loader.Ready && slabMeshLoader.item !== null && slabMeshLoader.item !== undefined ? slabMeshLoader.item.mesh : null
  readonly property Geometry slabDashMesh: slabMeshLoader.status === Loader.Ready && slabMeshLoader.item !== null && slabMeshLoader.item !== undefined ? slabMeshLoader.item.dashMesh : null
  readonly property int slabLoaderStatus: slabMeshLoader.status
  property bool slabWarned: false
  onSlabLoaderStatusChanged: {
    // Distinguish broken SlabMesh.qml from missing Helpers in the warn.
    if (slabMeshLoader.status === Loader.Error && !cube.slabWarned) {
      cube.slabWarned = true;
      console.warn("kube-effect: slab mesh unavailable (QtQuick3D.Helpers missing or SlabMesh.qml broken?); window layers stay FLAT (status=" + slabMeshLoader.status + ")");
    }
  }
  // DebugOverlay slab field: live numbers of the current face's first
  // shown layer (box/grab sizes, frame provenance, eff thickness, mesh).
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
    const summary = wl.slabDebugSummary();
    return summary === "" ? "idle" : summary;
  }

  Repeater3D {
    id: faceRepeater
    model: KWinComponents.VirtualDesktopModel {}
    delegate: CubeFace {
      faceSize: cube.faceSize
      faceOpacity: cube.faceOpacity
      // Rim sides fade with this (slabFacing): +1 looked at, <= 0 away.
      faceFacing: Math.cos((cube.faceAzimuth(index) - cube.cameraYawLive) * Math.PI / 180)
      screenName: cube.screenName
      screenGeometry: cube.screenGeometry
      windowModel: cube.windowModel
      // Arc mesh while the drum is active; null = flat rectangle.
      cylinderMesh: cube.cylinderMesh
      // NoCulling always: overlap is paint-order, not culling.
      cullMode: cube.faceCullMode
      // Every face renders always: inner sides through the gaps
      // ARE the virgin cube look; hiding them would open hull holes.
      // Overlap is paint order (op + blend in the overlay).
      // Arc mesh is already in face units: no 100-unit scale. The scale
      // lives on the face Model inside CubeFace so layer quads
      // do not inherit it twice.
      faceScale: cube.cylinderActive ? Qt.vector3d(1, 1, 1) : Qt.vector3d(faceSize.width / 100, faceSize.height / 100, 1)
      // Window layers: LOD decision + resolved numbers,
      // forwarded untouched (clamped above; budget in layerGeometry).
      layersActive: cube.layerFaceActive(index)
      layerGap: cube.layerGapResolved
      layerPlateOpacity: cube.layerPlateResolved
      layerOpacity: cube.layerOpacity
      // Slab: resolved request + colour + shared box (null = flat quad).
      layerThickness: cube.windowLayerThicknessResolved
      layerEdgeColor: cube.windowLayerEdgeResolved
      layerShadow: cube.windowLayerShadowResolved
      layerMarker: cube.windowLayerMarker
      layerRimMode: cube.windowLayerRimMode
      layerRimPercent: cube.windowLayerRimPercent
      slabBox: cube.slabMesh
      layerDashMesh: cube.slabDashMesh
      layerBboxProbe: cube.layerBboxProbe
      // Sheet: quads at the centre facing 0/180, separated by
      // +/-sheetGap (>= 2 units total, no Z-fight). One desktop keeps the
      // front at +sheetGap, the side the resting camera looks at.
      // Slots: angleTick * index with the 3-slot floor (1-2 desktops at
      // 0/120); the flat rectangle keeps sheet angles.
      eulerRotation.y: cube.faceAzimuth(index)
      position: {
        if (cube.isSheet) {
          return Qt.vector3d(0, 0, index === 0 ? cube.sheetGap : -cube.sheetGap);
        }
        // ONE placement rule for every solid: node at
        // faceDistance along its azimuth. The arc mesh is generated around
        // the node (axis at -R), so the same translate+rotate builds the
        // drum and gives each face a distinct world sort centroid.
        const transform = Qt.matrix4x4();
        transform.rotate(cube.angleTick * index, Qt.vector3d(0, 1, 0));
        return transform.times(Qt.vector3d(0, 0, cube.faceDistance));
      }
    }
  }
}
