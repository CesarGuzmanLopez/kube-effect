/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/globeGeometry.js" as GlobeGeo
import "../../domain/interior/starGeometry.js" as StarGeo
import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry
import "../../domain/common/geometry/floorGeometry.js" as FloorGeo
import "../../domain/common/geometry/wallGeometry.js" as WallGeo
import "../../views/interior"
import "../floor"

// qmllint: delegates and mesh holders are concrete components at runtime;
// KWin effects are unbound by upstream design.
// qmllint disable missing-property unqualified

Node {
  id: cube

  // Linear face separation in px; negative overlaps (polygon only).
  property real faceDisplacement: Constants.DEFAULT_CUBE_FACE_DISPLACEMENT
  // RAW WindowLayerThickness (Int 0..120 px, factory 24): slab edge depth
  // of each window layer. Resolved below; it never feeds the
  // displacement/radius formulas.
  property var windowLayerThicknessRaw: null
  // RAW WindowLayerEdgeColorOn (Bool, factory off) and WindowLayerEdgeColor
  // (Color, factory grey): a flat edge tint instead of the folded capture
  // stripe. RAW WindowLayerEdgeSolid (Bool, factory on): the edge walls write
  // depth so the layer reads as a solid slab. Resolved below.
  property var windowLayerEdgeColorOnRaw: null
  property var windowLayerEdgeColorRaw: null
  property var windowLayerEdgeSolidRaw: null
  // Face material opacity; ScreenView animates it with the turn.
  property real faceOpacity: 1
  // Grab LOD (1, 0.5 or 0.25) by camera distance: only the grab texture
  // shrinks; face, quads and caps keep faceSize.
  property real grabScale: 1
  // Resolved upstream by Constants.shape: >= 3 desktops pick drum vs
  // polygon; below 3, three-slot drum vs flat sheet.
  property int shape: Constants.Shape.Polygon
  // RAW GlobeCapShare: percentage of the SPHERE'S AREA both polar caps take
  // together. Resolved below; 0 closes the band at the poles.
  property var globeCapShare: null
  // RAW StarPointDepth (%): inner/outer point ratio of the even-count star
  // outline. Resolved below; only the point-per-panel branch reads it.
  property var starPointDepthRaw: null
  required property size faceSize
  // Screen identity passed to every DesktopView: delegates must not
  // resolve the target screen through dynamic scope.
  required property string screenName
  required property rect screenGeometry
  // Hull background, reused by the cap Background content. Static kcfg wired
  // in ScreenCube; Video paints as the background colour on the caps (no
  // second decoder).
  property int backgroundMode: Constants.Background.Image
  property string backgroundImageSource: ""
  property bool backgroundEquirect: true
  property int backgroundImageFit: Constants.DEFAULT_IMAGE_FIT
  property color backgroundColor: "#1b3fd8"
  property color backgroundColor2: "#ff8a00"
  property int backgroundGradientType: Constants.BackgroundGradientType.LinearVertical
  property int backgroundGradientStop: Constants.DEFAULT_GRADIENT_STOP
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
  // Globe intent at any count: gates the lune Loader. The spherical caps
  // follow globeActive (CapsPair), never the raw intent.
  readonly property bool isGlobe: shape === Constants.Shape.Globe
  // Star intent: 3-4 desktops and every ODD count fold the panels into an
  // inverted V; EVEN counts from 6 up fold ONE panel over each star point, so
  // all 2N outline sides are covered. Two layouts, never a crossing star: the
  // gap only moves the panels apart along the ring.
  readonly property bool isStar: shape === Constants.Shape.Star
  // Flat sheet: Polygon below 3 desktops, or the fallback when Cylinder
  // or Globe has no mesh. 0 faces = empty group node.
  readonly property bool isSheet: faceRepeater.count < 3 && !cylinderActive && !globeActive && !isStar
  // True only when the solid really closes at the current count: the sheet
  // and the 1-2 desktop star (part of the three-slot ring) are open, so the
  // tank and the caps stay off there. Everything else encloses a volume.
  readonly property bool volumeClosed: WallGeo.volumeClosed(cylinderActive, globeActive, faceRepeater.count)
  // Sphere lunes: one per desktop (no 3-slot floor), so 1 desktop wraps
  // the whole ball and 2 split it into hemispheres.
  readonly property int globeCount: Math.max(1, faceRepeater.count)
  // Slot tick: polygon 360/N, drum 120, sphere 360/desktops, fixed sheet;
  // the divisors are floored at 1 and never yield Infinity/NaN mid-sync.
  readonly property real angleTick: isSheet ? (faceRepeater.count === 2 ? 180 : 360) : globeActive ? 360 / globeCount : 360 / geometryCount
  // Distant/zoom radius: drum/sphere R, the star's outer points (fold ring
  // corners or star points), sheet half a face, polygon apothem. Branch
  // order is the contract: cylinderActive/globeActive FIRST, or faceDistance
  // and sheetGap form a binding loop when isSheet flips mid-evaluation.
  readonly property real viewRadius: cylinderActive || globeActive ? solidRadius : isStar ? starOuterRadius : isSheet ? 0.5 * faceSize.width : faceDistance
  // Half-separation of the sheet quads: 0.5 % of half a face, floor 1 (a
  // fixed 1 px Z-fights at 4K depth). Computed from faceSize, NOT from
  // viewRadius: that breaks the sheetGap/viewRadius/faceDistance cycle.
  readonly property real sheetGap: Math.max(1, 0.5 * faceSize.width * 0.005)
  // Real space g between desktops on every ring solid (the empty drum wedges
  // too). Negatives clamp to 0: an arc or a lune must measure exactly W or the
  // texture compresses. The polygon keeps its negative overlap.
  readonly property real faceGap: Math.max(0, isFinite(faceDisplacement) ? faceDisplacement : 0)
  // R = N*(W + g)/2pi with N = geometryCount and the user gap included.
  readonly property real cylinderRadius: Constants.cylinderRadius(geometryCount, faceSize.width, faceGap)
  // Sphere radius: R = N*(W + g)/2pi with N = globeCount (no 3-slot floor).
  // The lune spans its own W, so g/R stays open between neighbours.
  readonly property real globeRadius: Constants.globeRadius(globeCount, faceSize.width, faceGap)
  // GlobeCapShare: the only knob of the reserved polar zone, a share of the
  // sphere's area (capHalf = acos(1 - share/100), no per-desktop clamp).
  // Each side follows its own switch like the flat caps: an off side leaves
  // its polar area a hole (the band does not extend, no cap is drawn).
  readonly property int globeCapShareResolved: Constants.globeCapSharePercent(globeCapShare)
  // StarPointDepth: one clamp for the geometry below (40..95, factory 70).
  readonly property int starPointDepth: Constants.starPointDepth(starPointDepthRaw)
  // WindowLayerThickness: one clamp for every window layer (0..120,
  // factory 24; 0 = flat windows). ScreenCube is the only raw reader.
  readonly property int windowLayerThicknessResolved: LayerGeometry.windowLayerThickness(windowLayerThicknessRaw)
  // WindowLayerEdgeColorOn/Color: one edge treatment for every window layer
  // (factory off / #8c8c8c; a flat tint replaces the folded stripe). The Bool
  // goes through Constants.flag like every kcfg Bool; a Color entry reaches
  // QML as a colour value type, so the string guard only covers a
  // hand-edited kwinrc (same dispatch as Floor.qml/Interior.qml).
  readonly property bool layerEdgeColorOn: Constants.flag(cube.windowLayerEdgeColorOnRaw, false)
  readonly property color layerEdgeColor: {
    const raw = cube.windowLayerEdgeColorRaw;
    if (typeof raw === "string") {
      return LayerGeometry.edgeColor(raw);
    }
    if (raw !== null && raw !== undefined && typeof raw === "object") {
      return raw;
    }
    return LayerGeometry.DEFAULT_WINDOW_LAYER_EDGE_COLOR;
  }
  // WindowLayerEdgeSolid (Bool, factory on): the slab edge writes depth, so
  // the near wall hides the background and the far side of the layer. Off
  // stops that depth write only: the edge still blends over what is behind
  // it (not fully translucent), and with the write on an alpha-0 fragment
  // still writes depth.
  readonly property bool layerEdgeDepthWrite: Constants.flag(cube.windowLayerEdgeSolidRaw, true)
  readonly property bool globeCapsOn: capTop || capBottom
  // Latitude half-span of one lune and the polar cap half-angle: they add up
  // to the quarter turn (band + 2 caps = 180 deg). globeGeometry.js owns the
  // area share and the tessellation.
  readonly property real globeHalfSpan: GlobeGeo.globeLuneHalfSpan(globeCapShareResolved)
  readonly property real globeCapHalf: GlobeGeo.globeCapHalfAngle(globeCapShareResolved)
  readonly property int globeSegU: GlobeGeo.globeSegU(globeCount)
  // Radius the camera and the solid measure: the drum/sphere R.
  readonly property real solidRadius: globeActive ? globeRadius : cylinderRadius
  // Star layout by parity (starGeometry.js owns the rule): 3-4 and every ODD
  // count FOLD each panel into an inverted V (crease towards the axis, outer
  // corners on the ring N-gon vertices). EVEN counts from 6 up fold ONE panel
  // per star point: the desktop spans the two sides meeting at an outer
  // vertex, so all 2N sides carry a panel and no desktop can cross a
  // neighbour (each panel owns its sector; the face gap opens g/2 at each
  // end of its side and the full lid still closes over the slit).
  readonly property int starSlots: Math.max(3, faceRepeater.count)
  readonly property bool starPointPanels: isStar && StarGeo.starPointPanels(starSlots)
  readonly property bool starFolded: isStar && !starPointPanels
  // Fold branch: the angle shrinks with few desktops so the ring closes and
  // the crease leaves room for the interior. The node sits on the ring
  // APOTHEM (panel corners g/2 inside the N-gon vertices, so neighbours leave
  // the gap) and the camera frames the circumradius.
  readonly property real starTent: StarGeo.starTentDegrees(faceSize.width, starSlots, Constants.STAR_TENT_DEG)
  readonly property real starRingRadius: StarGeo.starRingRadius(faceSize.width, starSlots, starTent, faceGap)
  readonly property real starFoldOuterRadius: StarGeo.starOuterRadius(faceSize.width, starSlots, starTent, faceGap)
  readonly property real starCreaseRadius: StarGeo.starInnerRadius(faceSize.width, starSlots, starTent, faceGap)
  // Panel corner of the folded branch: the glass edge, g/2 inside the ring
  // vertex. The gear lid reads it so it stays flush with the glass.
  readonly property real starPanelCornerRadius: starFolded ? StarGeo.starPanelCornerRadius(faceSize.width, starSlots, starTent, faceGap) : 0
  readonly property real starPanelCornerAngle: starFolded ? StarGeo.starPanelCornerAngle(faceSize.width, starSlots, starTent, faceGap) : 0
  // Point branch: the 2N-vertex outline is solved from StarPointDepth so each
  // side is half a face plus half the gap (g/2 open at each end); the panel's
  // fold is the point angle and the camera frames the outer points.
  readonly property real starPointOuterRadius: starPointPanels ? StarGeo.starPointOuterRadius(faceSize.width, starSlots, starPointDepth, faceGap) : 0
  readonly property real starPointInnerRadius: starPointPanels ? StarGeo.starPointInnerRadius(faceSize.width, starSlots, starPointDepth, faceGap) : 0
  readonly property real starPointAngle: starPointPanels ? StarGeo.starPointAngle(faceSize.width, starSlots, starPointDepth, faceGap) : 0
  // Layout-resolved values every consumer reads. Core = the surface the
  // panels touch (fold crease / closest approach of a point PANEL segment,
  // which ends at the corner once the gap unglues it from the notch); the
  // tank keeps the same STAR_WALL_MARGIN off it on both branches.
  readonly property real starCoreRadius: starFolded ? starCreaseRadius : StarGeo.starPointWallRadius(faceSize.width, starSlots, starPointDepth, faceGap)
  readonly property real starWallRadius: WallGeo.starTankRadius(starCoreRadius)
  readonly property real starOuterRadius: starFolded ? starFoldOuterRadius : starPointOuterRadius
  // Panel node distance: the fold ring apothem or the point crease.
  readonly property real starPanelRadius: starFolded ? starRingRadius : starPointOuterRadius
  // Tank of every shape, single source (wallGeometry.js): the star keeps a
  // tangency margin off its core, the drum its radius, the globe the ball
  // ONLY while its lune mesh exists (globeActive). A failed sphere falls back
  // to the polygon wall (apothem, half a face), so the tank never keeps ball
  // sizing over flat faces. Caps, floor plate and mirror size from these; the
  // globe's interior HEIGHT is the band half height (globeGeometry.js), so
  // content stays under the glass instead of filling the ball.
  readonly property var wall: WallGeo.solidWall({
    globeActive: cube.globeActive,
    cylinderActive: cube.cylinderActive,
    globeRadius: cube.globeRadius,
    cylinderRadius: cube.cylinderRadius,
    faceDistance: cube.isStar ? cube.starWallRadius : cube.faceDistance,
    faceHeight: cube.faceSize.height
  })
  readonly property real wallRadius: wall.radius
  readonly property real wallHalfHeight: wall.halfHeight
  // Floor plate footprint: the shape's closing surface, shared by the plate
  // and the mirrored caps. floorGeometry.js owns the mapping. The point star
  // passes its 2N outline and the SAME polygon the lid draws, so the plate
  // follows the walls; every other shape draws a disc (the drum and the ball
  // their radius, the folded star its gear lid, the polygon the cap corner
  // radius, the sheet half a face) and a globe without its mesh returns the
  // polygon plate.
  readonly property var floorShape: FloorGeo.shapeFootprint({
    wallRadius: cube.wallRadius,
    faceWidth: cube.faceSize.width,
    starPoints: cube.starPointPanels ? cube.starSlots : 0,
    starOuter: cube.starPointOuterRadius,
    starInner: cube.starPointInnerRadius,
    cylinderActive: cube.cylinderActive,
    globeActive: cube.globeActive,
    starFolded: cube.starFolded,
    starFoldOuter: cube.starFoldOuterRadius,
    sheet: cube.isSheet
  })
  readonly property real floorFootprint: floorShape.radius
  // Star polygon handed to floorGeometry.js: point count plus the outline
  // radii. Null for every disc footprint (null = no star).
  readonly property var floorStar: floorShape.star
  // Tank floor footprint (floorGeometry.tankFootprint): the seabed, the snow
  // ground and the garlands read this SAME mapping. On the globe it is the
  // equatorial band disc the tank floor sits on (globeBandRadius inset by
  // GLOBE_TANK_INSET, so the flat rim never crosses the tessellated band), not
  // the ball radius the plate uses below it. Both star layouts carry their 2N
  // outline: the point star the lid polygon, the folded star the gear of its
  // bottom (crease radius included), never the inscribed N-gon.
  readonly property var tankShape: FloorGeo.tankFootprint({
    wallRadius: cube.wallRadius,
    globeFloorRadius: cube.globeActive ? GlobeGeo.globeBandRadius(cube.globeRadius) : cube.wallRadius,
    faceWidth: cube.faceSize.width,
    starPoints: cube.isStar ? cube.starSlots : 0,
    starOuter: cube.starPointOuterRadius,
    starInner: cube.starPointInnerRadius,
    cylinderActive: cube.cylinderActive,
    globeActive: cube.globeActive,
    starFolded: cube.starFolded,
    starFoldOuter: cube.starFoldOuterRadius,
    starFoldInner: cube.starCreaseRadius,
    sheet: cube.isSheet
  })
  // Polygon apothem + displacement (can go negative, see safeViewRadius):
  // the flat face plane uses it; the star has its own wall.
  readonly property real polygonGap: LayerGeometry.finiteOr(faceDisplacement) !== null ? LayerGeometry.finiteOr(faceDisplacement) : Constants.DEFAULT_CUBE_FACE_DISPLACEMENT
  readonly property real polygonDistance: 0.5 * faceSize.width / Math.tan(angleTick * Math.PI / 360) + polygonGap
  // Distance to the face plane: sheet = sheetGap, drum/sphere = R, point
  // star = the crease (its panel is folded off the ring), else the polygon
  // apothem. The folded star keeps the apothem so its close pose does not
  // move. Without a mesh the flat values match the fallback faces.
  readonly property real faceDistance: isSheet ? sheetGap : cylinderActive || globeActive ? solidRadius : isStar && starPointPanels ? starPanelRadius : polygonDistance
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
    // The globe has one slot per desktop (no 3-slot floor), so the modulo
    // must follow the same count the tick came from. Both star layouts aim
    // on the slot grid (the point panel is symmetric about its outer point).
    const count = cube.globeActive ? cube.globeCount : geometryCount;
    let index = Math.round(azimuth / angleTick) % count;
    if (index < 0) {
      index += count;
    }
    // The delegate may not exist mid-sync: objectAt returns null and the
    // click handler must not dereference it.
    const face = faceRepeater.objectAt(index);
    return face !== null && face !== undefined ? face.desktop : null;
  }

  // Single source of the AIM azimuths (camera, clicks, arrows, states):
  // sheet 0/180; every ring layout follows the tick grid (slot 1 of the 1-2
  // drum sits at 120). The star's grid IS its panel grid on both layouts: the
  // folded ring rides the apothems and the point panel is symmetric about the
  // outer vertex, so every stop lands on a real panel face.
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
  // Sphere in effect: same equatorial ring as the drum, faces curved on
  // both axes; CapsPair closes the reserved polar area with the sphere's own
  // spherical caps (a side that is off leaves its polar area a hole).
  property bool globeWarned: false
  Loader {
    id: globeMeshLoader
    active: cube.isGlobe
    source: "GlobePatchMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !cube.globeWarned) {
        cube.globeWarned = true;
        console.warn("kube-effect: globe patch mesh unavailable (QtQuick3D.Helpers missing?); the sphere falls back to faces");
      }
    }
    onLoaded: {
      // Bind, not assign: KCM/resize can change (W, H, R) while open.
      item.faceWidth = Qt.binding(() => cube.faceSize.width);
      item.radius = Qt.binding(() => cube.globeRadius);
      item.segmentsU = Qt.binding(() => cube.globeSegU);
      item.sharePercent = Qt.binding(() => cube.globeCapShareResolved);
    }
  }
  // Loader.Ready can still hand a transient null item (guard).
  readonly property Geometry globeMesh: globeMeshLoader.status === Loader.Ready && globeMeshLoader.item !== null && globeMeshLoader.item !== undefined ? globeMeshLoader.item.mesh : null
  // Sphere in effect = asked AND mesh exists. Without mesh the flat
  // sheet/polygon values and rectangles return.
  readonly property bool globeActive: isGlobe && globeMesh !== null
  // Star mesh (folded inverted-V branch): one buffer shared by every panel.
  property bool starWarned: false
  Loader {
    id: starMeshLoader
    active: cube.starFolded
    source: "StarPanelMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !cube.starWarned) {
        cube.starWarned = true;
        console.warn("kube-effect: star panel mesh unavailable (QtQuick3D.Helpers missing?); the star falls back to flat faces");
      }
    }
    onLoaded: {
      item.faceWidth = Qt.binding(() => cube.faceSize.width);
      item.faceHeight = Qt.binding(() => cube.faceSize.height);
      item.tentDegrees = Qt.binding(() => cube.starTent);
    }
  }
  readonly property Geometry starMesh: starMeshLoader.status === Loader.Ready && starMeshLoader.item !== null && starMeshLoader.item !== undefined ? starMeshLoader.item.mesh : null
  readonly property bool starFoldActive: starFolded && starMesh !== null
  // Point-star mesh (even counts 6+): one desktop folded over each star point.
  property bool starPointWarned: false
  Loader {
    id: starPointMeshLoader
    active: cube.starPointPanels
    source: "StarPointMesh.qml"
    onStatusChanged: {
      if (status === Loader.Error && !cube.starPointWarned) {
        cube.starPointWarned = true;
        console.warn("kube-effect: star point mesh unavailable (QtQuick3D.Helpers missing?); the star falls back to flat faces");
      }
    }
    onLoaded: {
      item.faceWidth = Qt.binding(() => cube.faceSize.width);
      item.faceHeight = Qt.binding(() => cube.faceSize.height);
      item.pointDegrees = Qt.binding(() => cube.starPointAngle);
    }
  }
  readonly property Geometry starPointMesh: starPointMeshLoader.status === Loader.Ready && starPointMeshLoader.item !== null && starPointMeshLoader.item !== undefined ? starPointMeshLoader.item.mesh : null
  readonly property bool starPointActive: starPointPanels && starPointMesh !== null
  // Geometry every face draws: curved drum/globe mesh, either star mesh or
  // null for the flat rectangle (Polygon and the sheet).
  readonly property Geometry faceMesh: cylinderMesh !== null ? cylinderMesh : globeMesh !== null ? globeMesh : starFoldActive ? starMesh : starPointActive ? starPointMesh : null

  // Face scale: the arc/globe/star meshes are already in px; the flat
  // #Rectangle path multiplies by faceSize/100.
  readonly property vector3d faceScale: cylinderActive || globeActive || starFoldActive || starPointActive ? Qt.vector3d(1, 1, 1) : Qt.vector3d(faceSize.width / 100, faceSize.height / 100, 1)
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
  // Solid geometry port the interior reads instead of knowing Cube.
  VolumePort {
    id: interiorVolume
    halfX: cube.isSheet ? cube.faceSize.width / 2 : cube.wallRadius
    halfY: cube.globeActive ? GlobeGeo.globeBandHalfHeight(cube.globeRadius, cube.globeCapShareResolved) : cube.wallHalfHeight
    halfZ: cube.isSheet ? cube.faceSize.width / 2 : cube.wallRadius
    isSheet: cube.isSheet
    facePlaneDistance: cube.isStar ? cube.starPanelRadius : cube.wallRadius
    sheetGap: cube.sheetGap
    shape: cube.shape
    globeActive: cube.globeActive
    globeRadius: cube.globeRadius
    globeCapShare: cube.globeCapShareResolved
    starPanelRadius: cube.starPanelRadius
    volumeClosed: cube.volumeClosed
    faceCount: cube.faceCount
    currentFaceIndex: cube.currentFaceIndex
    faceSize: cube.faceSize
    interiorCameraRotation: cube.interiorCameraRotation
    wallRadius: cube.wallRadius
    wallHalfHeight: cube.wallHalfHeight
    cylinderActive: cube.cylinderActive
    geometryCount: cube.geometryCount
    starPointPanels: cube.starPointPanels
    tankShape: cube.tankShape
    faceAzimuthSource: index => cube.faceAzimuth(index)
  }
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
    volume: interiorVolume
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
    volume: interiorVolume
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

  // Each window becomes a quad pushed outwards by stacking rank (flat on the
  // tangent plane, or following the face surface while WindowLayerDeform is
  // on); the face grab releases exactly those ids (a plate at z=-2 veils the
  // holes on flat faces). Resolved via layerGeometry.js; nothing here feeds
  // the geometry radii.
  property bool windowLayering: false
  property int windowLayerGap: LayerGeometry.GAP_DEFAULT
  property int windowLayerLodFaces: LayerGeometry.LOD_FACES_DEFAULT
  property real windowLayerPlateOpacity: LayerGeometry.PLATE_OPACITY_DEFAULT
  // WindowLayerDeform (Bool, factory ON): the window becomes the surface — a
  // subdivided patch on the sphere and the drum (radial normals) and two
  // flat halves on the star; OFF keeps every quad on the plane tangent to the
  // face centre (the classic look).
  property var windowLayerDeform: LayerGeometry.DEFORM_DEFAULT
  readonly property bool windowLayerDeformResolved: LayerGeometry.deformEnabled(cube.windowLayerDeform)
  // Diagnostic frames: red screen (ScreenView), blue desktop and green
  // windows inside the cube scene; wired once in ScreenCube.
  property bool diagnosticFrame: false
  // Calibration seam: null at runtime; a test stub injects a contentRect
  // so the measurement state machine runs offscreen (no live window).
  property var layerBboxProbe: null
  // Effective pile opacity, animated in ScreenView like faceOpacity.
  property real layerOpacity: 1
  // Surface the quads follow while WindowLayerDeform is on: "sphere",
  // "cylinder", "star" or "flat". The star counts only once its panel mesh is
  // mounted (a failed mesh really is a flat face).
  readonly property string layerSurfaceKind: cube.globeActive ? "sphere" : cube.cylinderActive ? "cylinder" : cube.starFoldActive || cube.starPointActive ? "star" : "flat"
  // Globe lune placement: the ball radius and the band's latitude half-span
  // every quad centre reads (layerGeometry.globeLayerPlacement). 0 on every
  // other shape, where the flat pile keeps the face plane.
  readonly property real layerSphereRadius: cube.globeActive ? cube.globeRadius : 0
  readonly property real layerBandHalfSpan: cube.globeActive ? cube.globeHalfSpan : 0
  // Drum arc placement radius and the star fold: the tent (inverted-V
  // branch) or the outline point angle (one panel per star point).
  readonly property real layerCylinderRadius: cube.cylinderActive ? cube.cylinderRadius : 0
  readonly property bool layerStarPoint: cube.starPointActive
  readonly property real layerStarAngle: cube.starPointActive ? cube.starPointAngle : cube.starTent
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
    // Curved and folded faces keep layering on: sphere and drum windows are
    // bent patches on their surface, each star window is bent at the crease
    // (WindowLayerDeform off falls back to the flat tangent plane).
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
      windowLayerThickness: cube.windowLayerThicknessResolved
      layerEdgeColorOn: cube.layerEdgeColorOn
      layerEdgeColor: cube.layerEdgeColor
      layerEdgeDepthWrite: cube.layerEdgeDepthWrite
      faceOpacity: cube.faceOpacity
      grabScale: cube.grabScale
      screenName: cube.screenName
      screenGeometry: cube.screenGeometry
      windowModel: cube.windowModel
      // Arc/patch/star mesh while that layout is active; null = flat rectangle.
      cylinderMesh: cube.faceMesh
      // NoCulling always: overlap is paint-order, not culling.
      cullMode: cube.faceCullMode
      // Every face always renders: the inner wall shows through the gaps.
      // The arc mesh is already in face units; the scale
      // lives on the face Model inside CubeFace so quads inherit it once.
      faceScale: cube.faceScale
      // Window layers: LOD decision + resolved numbers, forwarded untouched.
      diagnosticFrame: cube.diagnosticFrame
      layersActive: cube.layerFaceActive(index)
      layerGap: cube.layerGapResolved
      layerPlateOpacity: cube.layerPlateResolved
      layerOpacity: cube.layerOpacity
      layerBboxProbe: cube.layerBboxProbe
      // Surface placement while WindowLayerDeform is on, and its numbers.
      layerSurface: cube.layerSurfaceKind
      layerDeform: cube.windowLayerDeformResolved
      layerSphereRadius: cube.layerSphereRadius
      layerBandHalfSpan: cube.layerBandHalfSpan
      layerCylinderRadius: cube.layerCylinderRadius
      layerStarPoint: cube.layerStarPoint
      layerStarAngle: cube.layerStarAngle
      // Sheet: faces at +/-sheetGap (no Z-fight), the first facing the
      // resting camera. The node turns to its aim azimuth and rides it at its
      // distance (drum/polygon: angleTick * index, 3-slot floor on 1-2
      // desktops; star: the ring apothem or the point crease).
      eulerRotation.y: cube.faceAzimuth(index)
      position: {
        if (cube.isSheet) {
          return Qt.vector3d(0, 0, index === 0 ? cube.sheetGap : -cube.sheetGap);
        }
        // Star: folded nodes ride the ring apothem, point nodes the crease.
        // Other solids put the node on their face plane.
        const radius = cube.isStar ? cube.starPanelRadius : cube.faceDistance;
        const transform = Qt.matrix4x4();
        transform.rotate(cube.faceAzimuth(index), Qt.vector3d(0, 1, 0));
        return transform.times(Qt.vector3d(0, 0, radius));
      }
    }
  }
}
