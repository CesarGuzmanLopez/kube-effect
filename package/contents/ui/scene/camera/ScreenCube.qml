/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import "../cube"

import "../../domain/common/constants/core.js" as Constants

// qmllint: effect.* and effect.configuration.* are KWin context properties.
// qmllint disable unqualified

// Cube instance for one output: static effect wiring (RAW kcfg + Constants
// resolvers). ScreenScene feeds the live bindings at the call site.
Cube {
  id: cube

  // --- resolved booleans (ONE convention: Constants.flag) ---
  // DebugOverlay (Bool, factory off): the whole scene reads THIS, never the
  // key (scripts/check-config-owners.py keeps it that way).
  readonly property bool debugOverlay: Constants.flag(effect.configuration.DebugOverlay, false)
  // DiagnosticFrame (Bool, factory off): red screen / blue desktop / green
  // windows; same single-owner rule as DebugOverlay.
  diagnosticFrame: Constants.flag(effect.configuration.DiagnosticFrame, false)

  // --- solid (RAW kcfg; resolved in Cube.qml) ---
  faceDisplacement: effect.configuration.CubeFaceDisplacement
  // DistanceFactor (Double 0.5..5, factory 1.75): distant-state zoom factor,
  // validated by its module resolver.
  readonly property real distanceFactor: Constants.distanceFactor(effect.configuration.DistanceFactor)
  // WindowLayerThickness: slab edge depth of each window layer; manual
  // only. Cube clamps it through
  // LayerGeometry.windowLayerThickness.
  windowLayerThicknessRaw: effect.configuration.WindowLayerThickness
  // WindowLayerEdgeColorOn/Color: flat edge tint of each window slab
  // instead of the folded capture stripe; manual only too. Cube resolves
  // the Bool through Constants.flag and the colour through
  // LayerGeometry.edgeColor. WindowLayerEdgeSolid (solid edge: the walls
  // write depth) rides the same group.
  windowLayerEdgeColorOnRaw: effect.configuration.WindowLayerEdgeColorOn
  windowLayerEdgeColorRaw: effect.configuration.WindowLayerEdgeColor
  // WindowLayerEdgeSolid: the edge writes depth so the layer reads as a solid
  // slab; Cube resolves it through Constants.flag.
  windowLayerEdgeSolidRaw: effect.configuration.WindowLayerEdgeSolid
  // Coerced to Polygon on a hand-edited value; Cube picks sheet vs drum below
  // 3 desktops.
  shape: Constants.shape(effect.configuration.Shape)
  // GlobeCapShare: share of the sphere area; Cube resolves
  // it and gates the cap pair.
  globeCapShare: effect.configuration.GlobeCapShare
  // StarPointDepth: star outline depth; Cube clamps it, only the
  // point-per-panel layout reads it.
  starPointDepthRaw: effect.configuration.StarPointDepth

  // --- background: the hull's source, reused by the Cap Background content ---
  // An empty SkyBox in Image mode paints the bundled panorama
  // (DEFAULT_PANORAMA_PATH).
  // BackgroundSpin (Double 0..5, factory 0.15): turns per 10 s; the
  // ScreenBackground clock drives the 360 probe, the flat image and the video
  // dome with it.
  // Every optional key goes through its module resolver, which validates the
  // value (never raw kcfg downstream).
  backgroundSpin: Constants.backgroundSpin(effect.configuration.BackgroundSpin)
  // DesktopLabels (Bool, factory on) and UnfoldOnOpen (Bool, factory off):
  // resolved once here like every other Bool (Constants.flag).
  desktopLabels: Constants.flag(effect.configuration.DesktopLabels, Constants.DEFAULT_DESKTOP_LABELS)
  desktopLabelPosition: Constants.desktopLabelPosition(effect.configuration.DesktopLabelPosition)
  desktopLabelSize: Constants.desktopLabelSize(effect.configuration.DesktopLabelSize)
  desktopLabelOpacity: Constants.desktopLabelOpacity(effect.configuration.DesktopLabelOpacity)
  unfoldOnOpen: Constants.flag(effect.configuration.UnfoldOnOpen, Constants.DEFAULT_UNFOLD_ON_OPEN)
  // SnowOverlay / SnowOverlayAmount / ReflectHull: resolved once here like
  // every other kcfg key (Bool through Constants.flag, Int through its range
  // resolver). Cube/Floor/faces read the resulting properties.
  snowOverlay: Constants.flag(effect.configuration.SnowOverlay, Constants.DEFAULT_SNOW_OVERLAY)
  snowOverlayAmount: Constants.snowOverlayAmount(effect.configuration.SnowOverlayAmount)
  reflectHull: Constants.flag(effect.configuration.ReflectHull, Constants.DEFAULT_REFLECT_HULL)
  backgroundMode: Constants.backgroundMode(effect.configuration.Background)
  backgroundImageSource: {
    const source = Constants.backgroundImageSource(effect.configuration.SkyBox);
    if (source.length > 0 || backgroundMode !== Constants.Background.Image) {
      return source;
    }
    return Qt.resolvedUrl("../../../" + Constants.DEFAULT_PANORAMA_PATH);
  }
  // 3D SkyBox lightProbe source: the bundled panorama ships a pre-baked
  // cubemap (.ktx) so QtQuick3D does not filter the equirect image at
  // runtime (Qt docs: IBL cubemap generation at startup is slow). A user
  // SkyBox keeps the source image path and its runtime IBL path.
  readonly property string backgroundLightProbeSource: {
    const source = Constants.backgroundImageSource(effect.configuration.SkyBox);
    if (source.length > 0 || backgroundMode !== Constants.Background.Image) {
      return source;
    }
    return Qt.resolvedUrl("../../../" + Constants.DEFAULT_LIGHT_PROBE_PATH);
  }
  // Readiness probe for the 3D SkyBox: default uses the small JPG (the
  // bundled KTX/EXR decode is not a useful readiness gate), custom SkyBox
  // keeps its own image path.
  readonly property string backgroundProbeSource: {
    const source = Constants.backgroundImageSource(effect.configuration.SkyBox);
    if (source.length > 0 || backgroundMode !== Constants.Background.Image) {
      return source;
    }
    return Qt.resolvedUrl("../../../" + Constants.DEFAULT_PANORAMA_PROBE_PATH);
  }
  backgroundEquirect: Constants.usesEquirectMapping(effect.configuration.BackgroundImageLayout)
  backgroundImageFit: Constants.imageFit(effect.configuration.BackgroundImageFit)
  backgroundColor: effect.configuration.BackgroundColor
  backgroundColor2: effect.configuration.BackgroundColor2
  backgroundGradientType: effect.configuration.BackgroundGradientType
  backgroundGradientStop: effect.configuration.BackgroundGradientStop

  // --- caps: RAW per-side kwinrc (resolved per cap in CapsPair) ---
  // RAW config; Cube resolves every enum and range, so a hand-edited kwinrc
  // cannot reach the paint with a broken index.
  capTop: effect.configuration.CapTop
  capBottom: effect.configuration.CapBottom
  capTopContent: effect.configuration.CapTopContent
  capBottomContent: effect.configuration.CapBottomContent
  capTopColor: effect.configuration.CapTopColor
  capBottomColor: effect.configuration.CapBottomColor
  capTopGradientType: effect.configuration.CapTopGradientType
  capBottomGradientType: effect.configuration.CapBottomGradientType
  capTopGradientStop: effect.configuration.CapTopGradientStop
  capBottomGradientStop: effect.configuration.CapBottomGradientStop
  capTopImage: effect.configuration.CapTopImage
  capBottomImage: effect.configuration.CapBottomImage
  capTopImageFit: effect.configuration.CapTopImageFit
  capBottomImageFit: effect.configuration.CapBottomImageFit
  capTopOpacity: effect.configuration.CapTopOpacity
  capBottomOpacity: effect.configuration.CapBottomOpacity
  capTopColor2: effect.configuration.CapTopColor2
  capBottomColor2: effect.configuration.CapBottomColor2

  // --- window layers: Bool flags resolved here; the rest RAW in WindowLayers ---
  windowLayering: Constants.flag(effect.configuration.WindowLayering, false)
  windowLayerGap: effect.configuration.WindowLayerGap
  windowLayerLodFaces: effect.configuration.WindowLayerLodFaces
  windowLayerPlateOpacity: effect.configuration.WindowLayerPlateOpacity
  windowLayerDeform: effect.configuration.WindowLayerDeform
  // WindowWobble / WindowDragMove (Bool, factory off): resolved once here
  // through Constants.flag like every other Bool key.
  windowWobble: Constants.flag(effect.configuration.WindowWobble, Constants.DEFAULT_WINDOW_WOBBLE)
  windowDragMove: Constants.flag(effect.configuration.WindowDragMove, Constants.DEFAULT_WINDOW_DRAG_MOVE)
  // DragInertia / WheelRotate (Bool, factory on/off): camera input modes,
  // resolved once here and passed to CubeCameraController.
  readonly property bool dragInertia: Constants.flag(effect.configuration.DragInertia, Constants.DEFAULT_DRAG_INERTIA)
  readonly property bool wheelRotate: Constants.flag(effect.configuration.WheelRotate, Constants.DEFAULT_WHEEL_ROTATE)
  // Open/close transition (enum, append-last; default Glide): Cube applies
  // Glide/Slide/Zoom pose math (whole solid), CubeFace applies Burn material.
  transitionMode: Constants.transition(effect.configuration.Transition)
  // WallMode (Bool, factory off): 2D grid/wall layout; Cube/ScreenView read
  // this resolved property and the cell gap reuses CubeFaceDisplacement.
  wallMode: Constants.flag(effect.configuration.WallMode, Constants.DEFAULT_WALL_MODE)
  // Fisheye (Bool, factory off): wide-angle camera lens (ScreenScene passes it
  // to CubeCameraController, which widens the FOV and compensates the radius).
  readonly property bool fisheye: Constants.flag(effect.configuration.Fisheye, Constants.DEFAULT_FISHEYE)
  // --- interior: image and model RAW (Interior.qml); spin resolved here ---
  interiorSource: effect.configuration.InteriorSource
  interiorModelFile: effect.configuration.ModelFile
  interiorModelExample: effect.configuration.ModelExample
  interiorModelScale: effect.configuration.ModelScale
  interiorModelClip: effect.configuration.ModelClip
  interiorImage: effect.configuration.InteriorImage
  interiorObject: effect.configuration.InteriorObject
  interiorFrame: effect.configuration.InteriorFrame
  interiorAnchorX: effect.configuration.InteriorAnchorX
  interiorAnchorY: effect.configuration.InteriorAnchorY
  interiorOffsetX: effect.configuration.InteriorOffsetX
  interiorOffsetY: effect.configuration.InteriorOffsetY
  interiorOffsetXUnits: effect.configuration.InteriorOffsetXUnits
  interiorOffsetYUnits: effect.configuration.InteriorOffsetYUnits
  interiorImageFacing: effect.configuration.InteriorImageFacing
  interiorSide: effect.configuration.InteriorSide
  interiorSpin: Constants.flag(effect.configuration.InteriorSpin, false)
  interiorColor: effect.configuration.InteriorColor
  interiorLightYaw: effect.configuration.InteriorLightYaw
  interiorLightPitch: effect.configuration.InteriorLightPitch
  interiorLowQuality: effect.configuration.LowQuality

  // --- interior: Atlantis tank RAW (resolved in Interior.qml) ---
  interiorAtlantisFishOn: effect.configuration.AtlantisFishOn
  interiorAtlantisFishCount: effect.configuration.AtlantisFishCount
  interiorAtlantisFishSize: effect.configuration.AtlantisFishSize
  interiorAtlantisFishSpeed: effect.configuration.AtlantisFishSpeed
  interiorAtlantisWaterOn: effect.configuration.AtlantisWaterOn
  interiorAtlantisWaterLevel: effect.configuration.AtlantisWaterLevel
  interiorAtlantisWaterOpacity: effect.configuration.AtlantisWaterOpacity
  interiorAtlantisSeabedOn: effect.configuration.AtlantisSeabedOn
  interiorAtlantisBubblesOn: effect.configuration.AtlantisBubblesOn
  interiorAtlantisSeed: effect.configuration.AtlantisSeed
  interiorAtlantisWaveAmplitude: effect.configuration.AtlantisWaveAmplitude
  interiorAtlantisWaveSpeed: effect.configuration.AtlantisWaveSpeed
  interiorAtlantisWaterQuality: effect.configuration.AtlantisWaterQuality
  interiorAtlantisBreachOn: effect.configuration.AtlantisBreachOn
  interiorAtlantisBreachRate: effect.configuration.AtlantisBreachRate

  // --- interior: Christmas RAW (resolved in Interior.qml) ---
  interiorChristmasTrees: effect.configuration.ChristmasTrees
  interiorChristmasGifts: effect.configuration.ChristmasGifts
  interiorChristmasSnow: effect.configuration.ChristmasSnow
  interiorChristmasSnowman: effect.configuration.ChristmasSnowman
  interiorChristmasSanta: effect.configuration.ChristmasSanta
  interiorChristmasLights: effect.configuration.ChristmasLights
  interiorChristmasGround: effect.configuration.ChristmasGround
  interiorChristmasSeed: effect.configuration.ChristmasSeed
  interiorChristmasLightMode: effect.configuration.ChristmasLightMode

  // --- floor + mirror: the Bool gates resolved here; the rest RAW in Floor ---
  floorEnabled: Constants.floorEnabled(effect.configuration.Floor)
  floorDistance: effect.configuration.FloorDistance
  floorSize: effect.configuration.FloorSize
  floorColor: effect.configuration.FloorColor
  floorIOR: effect.configuration.FloorIOR
  floorOpacity: effect.configuration.FloorOpacity
  // Only an explicit false drops that part of the mirror; the hull always
  // reflects while the floor shows.
  floorReflectWindows: Constants.floorReflectWindows(effect.configuration.FloorReflectWindows)
  floorReflectInterior: Constants.floorReflectInterior(effect.configuration.FloorReflectInterior)
}
