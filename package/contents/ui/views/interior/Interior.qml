/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Interior decorative object: raw kwinrc values resolve here and the solid
// geometry arrives through VolumePort. AssetUtils and Helpers stay behind
// Loaders.

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../scene/cube"

// qmllint: the declared base types hide members that exist at runtime.
// qmllint disable missing-property

Node {
  id: interior

  // The solid geometry port this object decorates; read only.
  required property VolumePort volume

  // === Inputs: RAW kcfg (Cube aliases bind here; resolvers below) ===
  // Raw kcfg values stay untyped: a null must reach the resolvers as such.
  property var sourceRaw: null
  property var modelFile: null
  property var modelExampleRaw: null
  property var modelScaleRaw: null
  property var modelClipRaw: null
  property var image: null
  property var objectRaw: null
  property var frameRaw: null
  property var anchorXRaw: null
  property var anchorYRaw: null
  property var offsetXRaw: null
  property var offsetYRaw: null
  property var offsetXUnitsRaw: null
  property var offsetYUnitsRaw: null
  property var facingRaw: null
  property var sideRaw: null
  property bool spin: false
  // Mirror copies freeze the clip pose: no second clip clock.
  property bool modelPlayback: true
  // Mirror copy input: the original's live angle (-1 spins on its own).
  property real spinCopyAngle: -1
  // Mirror swim feed: the copy follows this aquarium instead of simulating a
  // second school.
  property var atlantisSwimSource: null
  // Leader Atlantis block for water/seabed mesh sharing (mirror copy only).
  property var atlantisMeshSource: null
  // This Interior's Atlantis block (the mirror copy reads its meshes).
  readonly property var atlantisMeshLeader: atlantisBlock
  // Screen gate (drawOnThisScreen): hidden outputs run no clocks.
  property bool screenVisible: true
  // Effect gate: a closed cube keeps the subtree built but runs no
  // simulation.
  property bool sceneActive: false
  // Opening gate (openSettled): the aquarium builds on the settled cube.
  property bool openSettled: true
  // Props gate (propsHidden): expo, unfold, fold, burn and wall mode hide
  // the whole interior subtree, leaving only the faces.
  property bool expoHidden: false
  // Glide transition opacity for the whole solid (1 at rest, 0..1 fading).
  property real transitionOpacity: 1
  // Camera distance in solid radii (1 = touching, 8 = far). The interior LOD
  // keys on it; the cube geometry does not.
  property real viewRatio: 1
  // Extra LOD step for the floor reflection: one step coarser than the
  // leader.
  property int lodBias: 0
  readonly property int detailLevel: Math.min(2, (interior.viewRatio <= 2.5 ? 0 : interior.viewRatio <= 6 ? 1 : 2) + interior.lodBias)
  // Fast-spin disturbance 0..1: boosts cruise, jumps and the water/bubble
  // shake.
  property real disturbance: 0
  // The live aquarium block (the mirror reads it as swim leader).
  readonly property var aquariumBlock: atlantisBlock.aquariumBlock
  // Mirror fade input: the copy's materials ride the floor strength (the
  // original keeps 1).
  property real mirrorStrength: 1
  property var colorRaw: null
  property var lightYawRaw: null
  property var lightPitchRaw: null
  // Atlantis raw kwinrc values (resolved below).
  // LowQuality: sprite fish instead of the bundled .glb meshes.
  property var lowQualityRaw: null
  property var atlantisFishOnRaw: null
  property var atlantisFishCountRaw: null
  property var atlantisFishSizeRaw: null
  property var atlantisWaterOpacityRaw: null
  property var atlantisFishSpeedRaw: null
  property var atlantisWaterLevelRaw: null
  property var atlantisSeedRaw: null
  property var atlantisWaterOnRaw: null
  property var atlantisSeabedOnRaw: null
  property var atlantisBubblesOnRaw: null
  property var atlantisWaveAmplitudeRaw: null
  property var atlantisWaveSpeedRaw: null
  property var atlantisWaterQualityRaw: null
  property var atlantisBreachOnRaw: null
  property var atlantisBreachRateRaw: null
  // Christmas raw kwinrc values (resolved below).
  property var christmasTreesRaw: null
  property var christmasGiftsRaw: null
  property var christmasSnowRaw: null
  property var christmasSnowmanRaw: null
  property var christmasSantaRaw: null
  property var christmasLightsRaw: null
  property var christmasGroundRaw: null
  property var christmasSeedRaw: null
  property var christmasLightModeRaw: null

  // --- Resolved helpers: source, placement, clock ---
  InteriorSource {
    id: source
    volume: interior.volume
    sourceRaw: interior.sourceRaw
    modelFile: interior.modelFile
    modelExampleRaw: interior.modelExampleRaw
    image: interior.image
    objectRaw: interior.objectRaw
    isMirrorCopy: interior.isMirrorCopy
    screenVisible: interior.screenVisible
  }
  // faceCount 0 means the desktop model is still syncing: re-run the volume
  // warn when it settles. A Connections child needs a default-property
  // parent, so it lives here instead of inside the QtObject InteriorSource.
  Connections {
    target: interior.volume
    function onFaceCountChanged() {
      source.checkAtlantisVolume();
    }
  }
  Component.onCompleted: {
    source.checkAll();
    clock.updateClock();
  }

  // LowQuality REQUEST (resolved kcfg). The failure fallback is the scene's
  // own: Aquarium/ChristmasScene add lowQualityEffective from their load gate.
  readonly property bool lowQuality: Constants.lowQuality(interior.lowQualityRaw)
  // Active while any source paints; the floor mirror reads it to show itself.
  readonly property bool interiorActive: source.interiorActive
  // Mirror copy: it reads the original's live angle and adds no light.
  readonly property bool isMirrorCopy: interior.spinCopyAngle >= 0
  // Fade for this block's materials: the copy rides the floor strength, the
  // original rides the Glide transition opacity.
  readonly property real mirrorOpacity: interior.transitionOpacity * (interior.isMirrorCopy ? interior.mirrorStrength : 1)
  // Live spin angle of the active source: the floor mirror copies it, so both
  // turn in phase.
  readonly property real spinAngle: source.modelActive ? (modelBranch.loaderItem !== null ? modelBranch.loaderItem.spinAngle : 0) : source.imageActive ? imageBranch.spinY : source.atlantisActive ? 0 : modelBranch.spinY
  // Warm-up starts as soon as the open gate arms so the tank build overlaps
  // the opening move (short interval: the gate already covers the settle).
  property bool atlantisReady: false
  Timer {
    interval: 30
    repeat: false
    running: source.atlantisWarm && interior.openSettled && interior.sceneActive
    onTriggered: interior.atlantisReady = true
  }

  // --- Resolved: placement (anchors, offsets, fit) ---
  readonly property int facingResolved: Constants.interiorImageFacing(facingRaw)
  // KConfigXT hands QColor objects (a color-typed binding coerces them); only
  // a hand-edited kwinrc brings a string, which the resolver validates.
  readonly property color colorResolved: typeof colorRaw === "string" ? Constants.interiorColor(colorRaw) : colorRaw === null || colorRaw === undefined ? Constants.INTERIOR_COLOR_DEFAULT : colorRaw
  readonly property real scaleMult: Constants.modelScale(modelScaleRaw)
  readonly property int frameResolved: Constants.interiorFrame(frameRaw)
  readonly property bool viewFrame: frameResolved === Constants.InteriorFrame.View
  // Fixed: rides the solid's local axes; only InteriorSpin rotates it.
  readonly property bool fixedFrame: frameResolved === Constants.InteriorFrame.Fixed
  // Atlantis and Christmas own the inner volume: anchors, offsets, frame and
  // side never move them, so the sheets, school and snow globe share one
  // identity frame.
  readonly property bool ownsVolume: source.atlantisActive || source.christmasActive
  readonly property real halfX: interior.volume.halfX

  InteriorPlacement {
    id: placed
    volume: interior.volume
    presetActive: source.presetActive
    imageActive: source.imageActive
    modelActive: source.modelActive
    imageReady: imageBranch.probeReady
    imageWidth: imageBranch.probeW
    imageHeight: imageBranch.probeH
    modelItem: modelBranch.loaderItem
    scaleMult: interior.scaleMult
    anchorXRaw: interior.anchorXRaw
    anchorYRaw: interior.anchorYRaw
    offsetXRaw: interior.offsetXRaw
    offsetYRaw: interior.offsetYRaw
    offsetXUnitsRaw: interior.offsetXUnitsRaw
    offsetYUnitsRaw: interior.offsetYUnitsRaw
    frameRaw: interior.frameRaw
    sideRaw: interior.sideRaw
    ownsVolume: interior.ownsVolume
    viewFrame: interior.viewFrame
  }
  readonly property var sourceBounds: placed.sourceBounds
  readonly property var fitResult: placed.fitResult
  readonly property real fit: placed.fit
  readonly property real unitScale: placed.unitScale
  readonly property real fitScale: placed.fitScale
  readonly property var halfExtents: placed.halfExtents
  readonly property real rotationY: placed.rotationY
  readonly property vector3d placement: placed.placement
  readonly property size imageFitSize: placed.imageFitSize
  position: placed.nodePosition
  // Source Off, hidden props or a fully transparent Glide hides the whole
  // subtree, light included.
  visible: source.interiorActive && !interior.expoHidden && interior.transitionOpacity > 0.001

  // Debug HUD field: source + the view-frame flag.
  readonly property string summary: {
    if (!source.interiorActive) {
      return "off";
    }
    let kind = source.atlantisActive ? "atlantis" : source.modelActive ? "model" : source.imageActive ? "img" : source.presetActive ? "preset:torus" : "off";
    if (interior.viewFrame) {
      kind += " view";
    }
    if (interior.fixedFrame) {
      kind += " quiet";
    }
    if (source.presetActive && interior.spin) {
      kind += " spin";
    }
    return kind;
  }

  // The one interior light (presets and the file model only; the image stays
  // NoLighting). Yaw sweeps the full circle, pitch the overhead band; garbage
  // answers the defaults.
  readonly property real lightYaw: Constants.interiorLightAngle(lightYawRaw, 20, -180, 180)
  readonly property real lightPitch: Constants.interiorLightAngle(lightPitchRaw, -35, -90, 90)
  DirectionalLight {
    visible: source.interiorActive && !interior.expoHidden && !interior.isMirrorCopy && interior.transitionOpacity > 0.001
    eulerRotation: Qt.vector3d(interior.lightPitch, interior.lightYaw, 0)
    color: "#ffffff"
    brightness: 0.9 * interior.transitionOpacity
    castsShadow: false
  }

  // --- Model branch (own file): user .glb holder + preset torus ----------
  InteriorModelBranch {
    id: modelBranch
    modelActive: source.modelActive
    screenVisible: interior.screenVisible
    sceneActive: interior.sceneActive
    sceneParent: interior
    modelSource: source.modelSource
    modelClip: Constants.modelClip(interior.modelClipRaw)
    fitHeight: interior.fit
    fitWidth: 2 * interior.halfX
    fitDepth: 2 * interior.halfX
    cameraRotation: interior.volume.interiorCameraRotation
    viewFrame: interior.viewFrame
    spin: interior.spin && interior.sceneActive && interior.screenVisible
    spinCopyAngle: interior.spinCopyAngle
    playback: interior.modelPlayback
    mirrorCopy: interior.isMirrorCopy
    mirrorOpacity: interior.mirrorOpacity
    presetActive: source.presetActive
    unitScale: interior.unitScale
    presetMaterial: interiorMaterials.preset
  }

  // Cube reads the holder for the debug overlay.
  property alias modelLoaderItem: modelBranch.loaderItem

  // --- Image branch (own file): billboard card + probe + texture -----------
  InteriorImageBranch {
    id: imageBranch
    imageActive: source.imageActive
    screenVisible: interior.screenVisible
    imageSource: source.imageSource
    fitWidth: interior.imageFitSize.width
    fitHeight: interior.imageFitSize.height
    fixedFrame: interior.fixedFrame
    facing: interior.facingResolved
    cameraRotation: interior.volume.interiorCameraRotation
    spin: interior.spin && interior.sceneActive && interior.screenVisible
    spinCopyAngle: interior.spinCopyAngle
    imageMaterial: interiorMaterials.image
  }

  // --- Shared materials (own file): tint + mirror fade ---------------------
  InteriorMaterials {
    id: interiorMaterials
    baseColor: interior.colorResolved
    mirrorCopy: interior.isMirrorCopy
    mirrorOpacity: interior.mirrorOpacity
    colorMap: imageBranch.texture
  }

  // --- Atlantis branch (own file): aquarium, water, seabed, flora, bubbles ---
  InteriorAtlantis {
    id: atlantisBlock
    volume: interior.volume
    disturbance: interior.disturbance
    warm: source.atlantisWarm
    ready: interior.atlantisReady
    sceneActive: interior.sceneActive
    lowQuality: interior.lowQuality
    viewRatio: interior.viewRatio
    followAquarium: interior.atlantisSwimSource
    followWaterMeshSource: interior.atlantisMeshSource
    followSeabedMeshSource: interior.atlantisMeshSource
    mirrorCopy: interior.isMirrorCopy
    mirrorOpacity: interior.mirrorOpacity
    atlantisFishOnRaw: interior.atlantisFishOnRaw
    atlantisFishCountRaw: interior.atlantisFishCountRaw
    atlantisFishSizeRaw: interior.atlantisFishSizeRaw
    atlantisWaterOpacityRaw: interior.atlantisWaterOpacityRaw
    atlantisFishSpeedRaw: interior.atlantisFishSpeedRaw
    atlantisWaterLevelRaw: interior.atlantisWaterLevelRaw
    atlantisSeedRaw: interior.atlantisSeedRaw
    atlantisWaterOnRaw: interior.atlantisWaterOnRaw
    atlantisSeabedOnRaw: interior.atlantisSeabedOnRaw
    atlantisBubblesOnRaw: interior.atlantisBubblesOnRaw
    atlantisWaveAmplitudeRaw: interior.atlantisWaveAmplitudeRaw
    atlantisWaveSpeedRaw: interior.atlantisWaveSpeedRaw
    atlantisWaterQualityRaw: interior.atlantisWaterQualityRaw
    atlantisBreachOnRaw: interior.atlantisBreachOnRaw
    atlantisBreachRateRaw: interior.atlantisBreachRateRaw
  }

  // --- Christmas branch (own file): snow globe props, snow, lights ---------
  InteriorChristmas {
    id: christmasBlock
    volume: interior.volume
    active: source.christmasActive
    screenVisible: interior.screenVisible
    sceneActive: interior.sceneActive
    disturbance: interior.disturbance
    lowQuality: interior.lowQuality
    mirrorCopy: interior.isMirrorCopy
    mirrorOpacity: interior.mirrorOpacity
    christmasTreesRaw: interior.christmasTreesRaw
    christmasGiftsRaw: interior.christmasGiftsRaw
    christmasSnowRaw: interior.christmasSnowRaw
    christmasSnowmanRaw: interior.christmasSnowmanRaw
    christmasSantaRaw: interior.christmasSantaRaw
    christmasLightsRaw: interior.christmasLightsRaw
    christmasGroundRaw: interior.christmasGroundRaw
    christmasSeedRaw: interior.christmasSeedRaw
    christmasLightModeRaw: interior.christmasLightModeRaw
  }

  // --- Runtime: clock, debug ---
  InteriorClock {
    id: clock
    aquarium: interior.aquariumBlock
    atlantis: atlantisBlock
    branch: modelBranch
    christmasScene: christmasBlock
    christmasActive: source.christmasActive
    interiorActive: source.interiorActive
    screenVisible: interior.screenVisible
    sceneActive: interior.sceneActive
    atlantisActive: source.atlantisActive
    detailLevel: interior.detailLevel
    disturbance: interior.disturbance
    wallRadius: interior.volume.wallRadius
    debugDump: interior.debugDump
    fishCount: atlantisBlock.fishCount
  }
  property alias clockPhase: clock.clockPhase
  property alias clockInterval: clock.clockInterval
  property alias debugAquariumText: clock.debugAquariumText
  property bool debugDump: false
  function tickAll() {
    clock.tickAll();
  }
}
