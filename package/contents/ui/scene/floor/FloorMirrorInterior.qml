/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Mirror copy of the interior: same volume port, raw inputs and live spin
// angle as the real Interior, under the floor's mirror strength. Extracted
// from FloorMirror so the floor reflection stays small and the leader/mirror
// wiring is explicit.

import QtQuick

import "../../domain/common/constants/core.js" as Constants
import "../../views/interior"

// qmllint: interiorSource is the live leader Interior passed by FloorMirror;
// its resolved/raw members are read dynamically.
// qmllint disable missing-property

Interior {
  id: interiorMirror

  required property var interiorSource
  // True while the floor reflection is active (reflecting && reflectInterior).
  required property bool mirrorOn
  // Per-output paint gate from the Cube (drawOnThisScreen).
  required property bool screenOn
  // Mirror strength times the solid's transition opacity.
  required property real mirrorFade

  visible: mirrorOn && interiorMirror.interiorActive
  sourceRaw: mirrorOn ? interiorSource.sourceRaw : Constants.InteriorSource.Off
  modelFile: mirrorOn ? interiorSource.modelFile : null
  modelExampleRaw: mirrorOn ? interiorSource.modelExampleRaw : null
  modelScaleRaw: interiorSource.modelScaleRaw
  modelClipRaw: interiorSource.modelClipRaw
  image: mirrorOn ? interiorSource.image : null
  objectRaw: mirrorOn ? interiorSource.objectRaw : null
  frameRaw: interiorSource.frameRaw
  anchorXRaw: interiorSource.anchorXRaw
  anchorYRaw: interiorSource.anchorYRaw
  offsetXRaw: interiorSource.offsetXRaw
  offsetYRaw: interiorSource.offsetYRaw
  offsetXUnitsRaw: interiorSource.offsetXUnitsRaw
  offsetYUnitsRaw: interiorSource.offsetYUnitsRaw
  facingRaw: interiorSource.facingRaw
  sideRaw: interiorSource.sideRaw
  spin: false
  // Frozen clip pose: the copy follows transforms only.
  modelPlayback: false
  spinCopyAngle: mirrorOn ? interiorSource.spinAngle : -1
  // The copy's aquarium follows the original's transforms (one Boids
  // simulation, no second .glb read).
  atlantisSwimSource: mirrorOn ? interiorSource.aquariumBlock : null
  // Hidden outputs run no swim clock here either.
  screenVisible: mirrorOn && screenOn
  // Own bubbles/water clock (the leader's gate would freeze it), stopped in
  // far states; one LOD step coarser than the leader because the mat fades it.
  // Gate on the LEADER's level: detailLevel above includes lodBias, so
  // testing interiorMirror.detailLevel < 2 would stop the copy at the
  // leader's medium state (the default distant view) and kill the mirror.
  lodBias: 1
  sceneActive: mirrorOn && interiorSource.sceneActive && interiorSource.detailLevel < 2
  openSettled: interiorSource.openSettled
  viewRatio: interiorSource.viewRatio
  // Mirrors the leader's shake value.
  disturbance: interiorSource.disturbance
  // Same fade as the hull and the quads: one strength.
  mirrorStrength: interiorMirror.mirrorFade
  colorRaw: interiorSource.colorRaw
  lightYawRaw: interiorSource.lightYawRaw
  lightPitchRaw: interiorSource.lightPitchRaw
  // Quality is a leader decision; the copy never answers the schema default.
  lowQualityRaw: interiorSource.lowQualityRaw
  atlantisFishOnRaw: interiorSource.atlantisFishOnRaw
  atlantisFishCountRaw: interiorSource.atlantisFishCountRaw
  atlantisFishSizeRaw: interiorSource.atlantisFishSizeRaw
  atlantisFishSpeedRaw: interiorSource.atlantisFishSpeedRaw
  atlantisWaterOnRaw: interiorSource.atlantisWaterOnRaw
  atlantisWaterLevelRaw: interiorSource.atlantisWaterLevelRaw
  atlantisWaterOpacityRaw: interiorSource.atlantisWaterOpacityRaw
  atlantisWaveAmplitudeRaw: interiorSource.atlantisWaveAmplitudeRaw
  atlantisWaveSpeedRaw: interiorSource.atlantisWaveSpeedRaw
  atlantisWaterQualityRaw: interiorSource.atlantisWaterQualityRaw
  atlantisBreachOnRaw: interiorSource.atlantisBreachOnRaw
  atlantisBreachRateRaw: interiorSource.atlantisBreachRateRaw
  atlantisSeabedOnRaw: interiorSource.atlantisSeabedOnRaw
  atlantisBubblesOnRaw: interiorSource.atlantisBubblesOnRaw
  atlantisSeedRaw: interiorSource.atlantisSeedRaw
  // Christmas keys follow the leader's toggles.
  christmasTreesRaw: interiorSource.christmasTreesRaw
  christmasGiftsRaw: interiorSource.christmasGiftsRaw
  christmasSnowRaw: interiorSource.christmasSnowRaw
  christmasSnowmanRaw: interiorSource.christmasSnowmanRaw
  christmasSantaRaw: interiorSource.christmasSantaRaw
  christmasLightsRaw: interiorSource.christmasLightsRaw
  christmasGroundRaw: interiorSource.christmasGroundRaw
  christmasSeedRaw: interiorSource.christmasSeedRaw
  christmasLightModeRaw: interiorSource.christmasLightModeRaw
}
