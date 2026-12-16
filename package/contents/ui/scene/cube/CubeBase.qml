/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/transition.js" as TransitionMath
import "../../domain/interior/globeGeometry.js" as GlobeGeo
import "../../domain/common/geometry/gridLayout.js" as GridLayout
import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry
import "../../domain/common/geometry/wallGeometry.js" as WallGeo

// qmllint: delegates and mesh holders are concrete components at runtime;
// KWin effects are unbound by upstream design.
// qmllint disable missing-property unqualified

// Solid raw inputs and base shape/ring geometry of Cube. CubeGeometry adds
// the star/wall/floor/pose math; CubeLayer adds the mesh loaders, caps and
// window-layer state; Cube adds faces, interior and floor wiring.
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
  // Resolved in ScreenCube: animated background speed (turns per 10 s),
  // per-face desktop labels and the unfold-on-open flag/progress.
  property real backgroundSpin: Constants.DEFAULT_BACKGROUND_SPIN
  property bool desktopLabels: Constants.DEFAULT_DESKTOP_LABELS
  // Desktop label placement/size/opacity resolved in ScreenCube.
  property int desktopLabelPosition: Constants.DEFAULT_DESKTOP_LABEL_POSITION
  property int desktopLabelSize: Constants.DEFAULT_DESKTOP_LABEL_SIZE
  property int desktopLabelOpacity: Constants.DEFAULT_DESKTOP_LABEL_OPACITY
  property bool unfoldOnOpen: Constants.DEFAULT_UNFOLD_ON_OPEN
  property real unfoldProgress: 0
  // Expo/Grid mode (E in ScreenView): the faces become the same flat frontal
  // grid used by UnfoldOnOpen and WallMode; expoProgress animates the blend
  // 0..1 and hides caps, floor, mirror, interior and window layers while it is
  // active.
  property bool expoActive: false
  property real expoProgress: 0
  // Face index highlighted in the Expo grid (keyboard/pointer focus; -1 none).
  // CubeFace compares it with its delegate index.
  property int expoFocusIndex: -1
  // WallMode: flat 2D grid (shared grid layout) and selected cell index.
  property bool wallMode: false
  property int wallSelectedIndex: -1
  // Open/close transition: transitionMode is the resolved enum (ScreenCube),
  // transitionEffectiveMode is overridden by ScreenView when Burn falls back
  // to Glide, transitionProgress runs 0 (hidden) .. 1 (open).
  property int transitionMode: Constants.DEFAULT_TRANSITION
  property int transitionEffectiveMode: cube.transitionMode
  property real transitionProgress: 1
  property real transitionOpacity: 1
  property bool transitionFailed: false
  // Caps, floor, mirror and interior: hidden in Fold/Burn/Unfold/Expo and
  // faded with the whole solid in Glide. Layers ride the faces in Fold but
  // step out in Burn/Unfold/Expo.
  readonly property bool propsHidden: cube.wallMode || TransitionMath.propsHidden(cube.transitionEffectiveMode, cube.transitionProgress, cube.unfoldProgress, cube.expoProgress, cube.expoActive)
  readonly property bool layersHidden: cube.wallMode || TransitionMath.layersHidden(cube.transitionEffectiveMode, cube.transitionProgress, cube.unfoldProgress, cube.expoProgress, cube.expoActive)
  readonly property bool flatGridActive: cube.wallMode || TransitionMath.gridFlat(cube.unfoldProgress, cube.expoProgress, cube.expoActive)
  readonly property bool foldTransitionActive: cube.transitionEffectiveMode === Constants.Transition.Fold && cube.transitionProgress < 0.999
  signal transitionUnavailable(string reason)
  function noteTransitionUnavailable(reason) {
    if (cube.transitionFailed) {
      return;
    }
    cube.transitionFailed = true;
    cube.transitionUnavailable(reason);
  }
  onTransitionModeChanged: cube.transitionFailed = false
  // SnowOverlay / SnowOverlayAmount resolved upstream in ScreenCube.
  property bool snowOverlay: Constants.DEFAULT_SNOW_OVERLAY
  property int snowOverlayAmount: Constants.DEFAULT_SNOW_OVERLAY_AMOUNT
  // ReflectHull (resolved in ScreenCube) and the probe readiness passed by
  // ScreenView: the fake HDRI reflection only activates while a light probe
  // exists, so a colour/gradient background keeps the current render.
  property bool reflectHull: false
  property bool reflectHullProbeReady: false
  readonly property bool reflectHullActive: cube.reflectHull && cube.reflectHullProbeReady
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
  // filter (DesktopView), the layer filter (WindowLayers) and ScreenView's
  // WindowDragHandler geometry resolver (faces without layers) read it.
  property var windowModel: KWinComponents.WindowModel {}
  // Debug HUD only: ScreenView computes it while the HUD is on, so no
  // decomposition is paid otherwise.
  property real cameraYaw: 0
  // Slot floor: the drum below 3 desktops keeps three slots (empty ones
  // show the hull); tick, R and the HUD read this, never the raw count.
  readonly property int geometryCount: Math.max(3, cube.faceCount)
  // Live delegate count, bound by Cube; 0..2 mid-sync.
  property int faceCount: 0
  // Face index of the current desktop, bound by Cube; -1 mid-sync.
  property int currentFaceIndex: -1
  // Desktop object shown on this output (ScreenView binds it; the face deck
  // reads it to pick the aimed face).
  property var currentDesktop: null
  // Mesh-active inputs resolved by CubeLayer from the live Loader items.
  property bool cylinderActive: false
  property bool globeActive: false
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
  readonly property bool isSheet: cube.faceCount < 3 && !cylinderActive && !globeActive && !isStar
  // True only when the solid really closes at the current count: the sheet
  // and the 1-2 desktop star (part of the three-slot ring) are open, so the
  // tank and the caps stay off there. Everything else encloses a volume.
  readonly property bool volumeClosed: WallGeo.volumeClosed(cylinderActive, globeActive, cube.faceCount)
  // Sphere lunes: one per desktop (no 3-slot floor), so 1 desktop wraps
  // the whole ball and 2 split it into hemispheres.
  readonly property int globeCount: Math.max(1, cube.faceCount)
  // Slot tick: polygon 360/N, drum 120, sphere 360/desktops, fixed sheet;
  // the divisors are floored at 1 and never yield Infinity/NaN mid-sync.
  readonly property real angleTick: isSheet ? (cube.faceCount === 2 ? 180 : 360) : globeActive ? 360 / globeCount : 360 / geometryCount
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
  // Shared planar grid hints (KWin desktopGridWidth/Height; 0 = sqrt
  // fallback), bound by Cube for UnfoldOnOpen, Expo and WallMode alike.
  property int gridColsHint: 0
  property int gridRowsHint: 0
  // Single grid layout source (gridLayout.js): UnfoldOnOpen, Expo and WallMode
  // share the same cells, KWin hints, cube.faceGap gap, ragged rows and
  // bounding size. Faces stay frontal (z 0, rotations zero); the camera
  // controller frames unfoldWidth/Height and expoWidth/Height (identical).
  readonly property var gridLayoutData: GridLayout.gridLayout(cube.faceCount, cube.gridColsHint, cube.gridRowsHint, cube.faceSize, cube.faceGap)
  readonly property var wallLayoutData: cube.gridLayoutData
  readonly property var unfoldLayoutData: cube.gridLayoutData
  readonly property var expoLayoutData: cube.gridLayoutData
  readonly property real unfoldWidth: cube.gridLayoutData.width
  readonly property real unfoldHeight: cube.gridLayoutData.height
  readonly property real expoWidth: cube.gridLayoutData.width
  readonly property real expoHeight: cube.gridLayoutData.height
  readonly property int expoColumns: cube.gridLayoutData.cols
  readonly property int expoRows: cube.gridLayoutData.rows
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
  // Latitude half-span of one lune and the polar cap half-angle: they add up
  // to the quarter turn (band + 2 caps = 180 deg). globeGeometry.js owns the
  // area share and the tessellation.
  readonly property real globeHalfSpan: GlobeGeo.globeLuneHalfSpan(globeCapShareResolved)
  readonly property real globeCapHalf: GlobeGeo.globeCapHalfAngle(globeCapShareResolved)
  readonly property int globeSegU: GlobeGeo.globeSegU(globeCount)
  // Radius the camera and the solid measure: the drum/sphere R.
  readonly property real solidRadius: globeActive ? globeRadius : cylinderRadius
}
