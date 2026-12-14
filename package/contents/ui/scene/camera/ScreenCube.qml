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
// resolvers). ScreenView feeds the live bindings at the call site.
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
  // resolvePreset layers the user's JSON file over the factory Preset, then
  // the manual KCM value (None/Custom leave the factory layer empty).
  faceDisplacement: Constants.resolvePreset(effect.userPresetValues, effect.configuration.Preset, "CubeFaceDisplacement", effect.configuration.CubeFaceDisplacement)
  // WindowLayerThickness: slab edge depth of each window layer; manual
  // only (never a preset key). Cube clamps it through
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
  shape: Constants.shape(Constants.resolvePreset(effect.userPresetValues, effect.configuration.Preset, "Shape", effect.configuration.Shape))
  // GlobeCapShare: share of the sphere area, no preset overlay; Cube resolves
  // it and gates the cap pair.
  globeCapShare: effect.configuration.GlobeCapShare
  // StarPointDepth: star outline depth; Cube clamps it, only the
  // point-per-panel layout reads it.
  starPointDepthRaw: effect.configuration.StarPointDepth

  // --- background: the hull's source, reused by the Cap Background content ---
  // An empty SkyBox in Image mode paints the bundled panorama
  // (DEFAULT_PANORAMA_PATH).
  backgroundMode: Constants.backgroundMode(Constants.resolvePreset(effect.userPresetValues, effect.configuration.Preset, "Background", effect.configuration.Background))
  backgroundImageSource: {
    const source = Constants.backgroundImageSource(effect.configuration.SkyBox);
    if (source.length > 0 || backgroundMode !== Constants.Background.Image) {
      return source;
    }
    return Qt.resolvedUrl("../../../" + Constants.DEFAULT_PANORAMA_PATH);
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
  capTop: Constants.resolvePreset(effect.userPresetValues, effect.configuration.Preset, "CapTop", effect.configuration.CapTop)
  capBottom: Constants.resolvePreset(effect.userPresetValues, effect.configuration.Preset, "CapBottom", effect.configuration.CapBottom)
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

  // --- window layers: RAW keys (resolved in WindowLayers) ---
  windowLayering: Constants.flag(effect.configuration.WindowLayering, false)
  windowLayerGap: effect.configuration.WindowLayerGap
  windowLayerLodFaces: effect.configuration.WindowLayerLodFaces
  windowLayerPlateOpacity: effect.configuration.WindowLayerPlateOpacity
  windowLayerDeform: effect.configuration.WindowLayerDeform

  // --- interior: image, model and spin (RAW; resolved in Interior.qml) ---
  interiorSource: Constants.resolvePreset(effect.userPresetValues, effect.configuration.Preset, "InteriorSource", effect.configuration.InteriorSource)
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

  // --- floor + mirror: RAW keys (resolved in Floor/FloorMirror) ---
  floorEnabled: Constants.floorEnabled(Constants.resolvePreset(effect.userPresetValues, effect.configuration.Preset, "Floor", effect.configuration.Floor))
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
