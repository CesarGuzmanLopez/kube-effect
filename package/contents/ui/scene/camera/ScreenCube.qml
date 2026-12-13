/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import "../cube"

import "../../domain/common/constants/core.js" as Constants

// qmllint: effect.* and effect.configuration.* are KWin context properties.
// qmllint disable unqualified

// ScreenCube: the Cube instance for this screen. Static effect wiring
// (RAW kcfg + Constants resolvers) lives here; ScreenView feeds only the
// live bindings (pose, gate, LOD, opacities) at the call site.
Cube {
  id: cube

  // --- solid (RAW kcfg; resolved in Cube.qml) ---
  // A factory preset overlays these solid keys while set; None/Custom
  // answer the manual KCM values (all ScreenCube RAW keys resolve in Cube).
  faceDisplacement: Constants.presetPick(effect.configuration.Preset, "CubeFaceDisplacement", effect.configuration.CubeFaceDisplacement)
  // Constants.shape coerces any hand-edited kwinrc value to Polygon;
  // below 3 desktops Cube picks flat sheet vs three-slot drum.
  shape: Constants.shape(Constants.presetPick(effect.configuration.Preset, "Shape", effect.configuration.Shape))
  // GlobeCapShare: plain range key (no preset overlays it), a share of the
  // sphere's area; Cube resolves it and the cap pair capsOn gate.
  globeCapShare: effect.configuration.GlobeCapShare
  // StarPointDepth: plain range key for the even-count star outline; Cube
  // clamps it and only the point-per-panel branch reads it.
  starPointDepthRaw: effect.configuration.StarPointDepth

  // --- background: the hull's, reused by the cap Background content ---
  // Same resolution as ScreenView's 2D hull: an empty SkyBox in Image mode
  // paints the bundled panorama (DEFAULT_PANORAMA_PATH), never a new path.
  backgroundMode: Constants.backgroundMode(Constants.presetPick(effect.configuration.Preset, "Background", effect.configuration.Background))
  backgroundImageSource: {
    const source = Constants.backgroundImageSource(effect.configuration.SkyBox);
    if (source.length > 0 || backgroundMode !== Constants.Background.Image) {
      return source;
    }
    return Qt.resolvedUrl("../../../" + Constants.DEFAULT_PANORAMA_PATH);
  }
  backgroundEquirect: Constants.usesEquirectMapping(effect.configuration.BackgroundImageLayout, backgroundImageSource.length > 0)
  backgroundImageFit: Constants.imageFit(effect.configuration.BackgroundImageFit)
  backgroundColor: effect.configuration.BackgroundColor
  backgroundColor2: effect.configuration.BackgroundColor2
  backgroundGradientType: effect.configuration.BackgroundGradientType
  backgroundGradientStop: effect.configuration.BackgroundGradientStop

  // --- caps: RAW per-side kwinrc (resolved per cap in CapsPair) ---
  // Caps and window layers: RAW config values; Cube resolves every
  // enum/range through the pure helpers, so a hand-edited kwinrc cannot
  // reach the paint with a broken index or out-of-range value.
  capTop: Constants.presetPick(effect.configuration.Preset, "CapTop", effect.configuration.CapTop)
  capBottom: Constants.presetPick(effect.configuration.Preset, "CapBottom", effect.configuration.CapBottom)
  // Independent caps: raw per-side kwinrc values; CapsPair resolves
  // them per cap (the same raw pattern above).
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
  windowLayering: effect.configuration.WindowLayering !== false
  windowLayerGap: effect.configuration.WindowLayerGap
  windowLayerLodFaces: effect.configuration.WindowLayerLodFaces
  windowLayerPlateOpacity: effect.configuration.WindowLayerPlateOpacity
  windowLayerShadow: effect.configuration.WindowLayerShadow
  windowLayerDeform: effect.configuration.WindowLayerDeform
  interiorSource: Constants.presetPick(effect.configuration.Preset, "InteriorSource", effect.configuration.InteriorSource)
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
  interiorSpin: effect.configuration.InteriorSpin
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
  floorEnabled: Constants.floorEnabled(Constants.presetPick(effect.configuration.Preset, "Floor", effect.configuration.Floor))
  floorDistance: effect.configuration.FloorDistance
  floorSize: effect.configuration.FloorSize
  floorColor: effect.configuration.FloorColor
  floorIOR: effect.configuration.FloorIOR
  floorOpacity: effect.configuration.FloorOpacity
  // Reflection selectors: only an explicit false drops that part of the
  // mirror (default true); the hull always reflects while the floor shows.
  floorReflectWindows: Constants.floorReflectWindows(effect.configuration.FloorReflectWindows)
  floorReflectInterior: Constants.floorReflectInterior(effect.configuration.FloorReflectInterior)

  // Live bindings (camera pose, gate, LOD, opacities, screen identity)
  // stay at the ScreenView call site.
}
