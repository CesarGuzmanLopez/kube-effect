/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Interior decorative object: exactly one source paints (InteriorSource) and
// Off paints nothing. Raw kwinrc values resolve here; AssetUtils and Helpers
// stay behind Loaders. The solid geometry is read only.

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/interiorPlacement.js" as Placement
import "../../domain/aquarium/atlantisConstants.js" as Atlantis
import "../../domain/christmas/christmasConstants.js" as Christmas
import "../../domain/aquarium/atlantisWater.js" as WaterDynamics
import "../../domain/interior/globeGeometry.js" as GlobeGeo
import "../aquarium"
import "../christmas"

// qmllint: the declared base types hide members that exist at runtime.
// qmllint disable missing-property

Node {
  id: interior

  // The solid this object decorates; its geometry is read only.
  required property Node solid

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
  // Screen gate (drawOnThisScreen): hidden outputs run no clocks.
  property bool screenVisible: true
  // Effect gate: a closed cube keeps the subtree built but runs no
  // simulation.
  property bool sceneActive: false
  // Opening gate (openSettled): the aquarium builds on the settled cube.
  property bool openSettled: true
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
  readonly property var aquariumBlock: aquarium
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

  // --- Resolved: source selection (exactly one paints) ---
  // Indexes match the KCM combo order; inactive sources keep their values
  // stored.
  readonly property int sourceResolved: Constants.interiorSource(sourceRaw)
  // Example override: a picked example replaces the manual file; None
  // answers "". Paths are relative to contents/, resolved as "../../../" +
  // path.
  readonly property string examplePath: Constants.examplePath(Constants.modelExample(modelExampleRaw))
  readonly property string exampleSource: examplePath.length > 0 ? Qt.resolvedUrl("../../../" + examplePath) : ""
  readonly property string modelSource: exampleSource.length > 0 ? exampleSource : Constants.modelSource(modelFile)
  readonly property bool modelActive: sourceResolved === Constants.InteriorSource.Model && modelSource.length > 0
  // Model source with nothing to paint: warn once per holder; the flag resets
  // when a source comes back.
  property bool emptyModelWarned: false
  function checkEmptyModelSource() {
    if (interior.modelSource.length > 0) {
      interior.emptyModelWarned = false;
      return;
    }
    if (interior.sourceResolved === Constants.InteriorSource.Model && !interior.emptyModelWarned) {
      interior.emptyModelWarned = true;
      console.warn("kube-effect: interior source Model with no file and no example; nothing paints");
    }
  }
  onModelSourceChanged: interior.checkEmptyModelSource()
  onSourceResolvedChanged: {
    interior.checkEmptyModelSource();
    interior.checkAtlantisVolume();
    interior.checkImageSource();
  }
  onAtlantisActiveChanged: interior.checkAtlantisVolume()
  // The desktop model settles after us (faceCount 0 -> N): re-run the volume
  // warn.
  Connections {
    target: interior.solid
    function onFaceCountChanged() {
      interior.checkAtlantisVolume();
    }
  }
  Component.onCompleted: {
    interior.checkEmptyModelSource();
    interior.checkAtlantisVolume();
    interior.checkImageSource();
    interior.updateClock();
  }
  // Volume warn: once per holder with no enclosed volume; the mirror copy
  // stays silent.
  property bool atlantisVolumeWarned: false
  function checkAtlantisVolume() {
    if (Atlantis.atlantisVolumeOk(interior.solid.volumeClosed)) {
      interior.atlantisVolumeWarned = false;
      return;
    }
    // faceCount 0 means the desktop model is still syncing.
    if (interior.solid.faceCount < 1) {
      return;
    }
    if (interior.sourceResolved === Constants.InteriorSource.Atlantis && !interior.isMirrorCopy && !interior.atlantisVolumeWarned) {
      interior.atlantisVolumeWarned = true;
      console.warn("kube-effect: the interior needs a closed solid; the flat sheet (Polygon, 1-2 desktops) and the 1-2 desktop star paint nothing");
    }
  }
  readonly property string imageSource: Constants.interiorImageSource(image)
  readonly property bool imageActive: sourceResolved === Constants.InteriorSource.Image && !modelActive && imageSource.length > 0
  // Image selected with no usable file: the cube stays empty.
  property bool imageEmptyWarned: false
  onImageSourceChanged: interior.checkImageSource()
  function checkImageSource() {
    if (interior.sourceResolved !== Constants.InteriorSource.Image || interior.imageSource.length > 0) {
      interior.imageEmptyWarned = false;
      return;
    }
    if (!interior.imageEmptyWarned) {
      interior.imageEmptyWarned = true;
      console.warn("kube-effect: InteriorSource=Image but InteriorImage is empty or not a local file; pick a PNG/JPG in the KCM (Interior -> 2D image)");
    }
  }
  readonly property int preset: sourceResolved === Constants.InteriorSource.Shape ? Constants.interiorObject(objectRaw) : Constants.InteriorObject.Off
  readonly property bool presetActive: preset !== Constants.InteriorObject.Off
  // Volume gate: Atlantis paints only inside a closed solid. Every child and
  // the swim clock gate on this flag (the mirror copy inherits it).
  readonly property bool atlantisActive: sourceResolved === Constants.InteriorSource.Atlantis && Atlantis.atlantisVolumeOk(solid.volumeClosed)
  // Christmas: the same closed-volume gate as the aquarium.
  readonly property bool christmasActive: sourceResolved === Constants.InteriorSource.Christmas && Atlantis.atlantisVolumeOk(solid.volumeClosed)
  // Heavy children (one loader per fish or plant) build only where they can
  // paint: Atlantis source, closed solid, visible screen.
  readonly property bool atlantisWarm: sourceResolved === Constants.InteriorSource.Atlantis && Atlantis.atlantisVolumeOk(solid.volumeClosed) && interior.screenVisible
  property bool atlantisReady: false
  Timer {
    interval: 120
    repeat: false
    running: interior.atlantisWarm && interior.openSettled
    onTriggered: interior.atlantisReady = true
  }
  readonly property bool interiorActive: modelActive || imageActive || presetActive || atlantisActive || christmasActive
  // --- Resolved: Christmas (pure helpers; garbage -> schema default) ---
  readonly property int christmasTrees: Christmas.christmasTrees(christmasTreesRaw)
  readonly property int christmasGifts: Christmas.christmasGifts(christmasGiftsRaw)
  readonly property int christmasSnow: Christmas.christmasSnow(christmasSnowRaw)
  readonly property bool christmasSnowman: Christmas.christmasSnowman(christmasSnowmanRaw)
  readonly property bool christmasSanta: Christmas.christmasSanta(christmasSantaRaw)
  readonly property bool christmasLights: Christmas.christmasLights(christmasLightsRaw)
  readonly property bool christmasGround: Christmas.christmasGround(christmasGroundRaw)
  readonly property int christmasSeed: Christmas.christmasSeed(christmasSeedRaw)
  readonly property int christmasLightMode: Christmas.christmasLightMode(christmasLightModeRaw)
  // --- Resolved: Atlantis tank (pure helpers; garbage -> schema default) ---
  // LowQuality REQUEST (resolved kcfg). The failure fallback is the scene's
  // own: Aquarium/ChristmasScene add lowQualityEffective from their load gate.
  readonly property bool lowQuality: Constants.lowQuality(interior.lowQualityRaw)
  readonly property bool atlantisFishOn: Atlantis.atlantisFishOn(atlantisFishOnRaw)
  readonly property int atlantisFishCount: Atlantis.atlantisFishCount(atlantisFishCountRaw)
  readonly property int atlantisFishSize: Atlantis.atlantisFishSize(atlantisFishSizeRaw)
  readonly property int atlantisWaterOpacity: Atlantis.atlantisWaterOpacity(atlantisWaterOpacityRaw)
  readonly property real atlantisFishSpeed: Atlantis.atlantisFishSpeed(atlantisFishSpeedRaw)
  readonly property int atlantisWaterLevel: Atlantis.atlantisWaterLevel(atlantisWaterLevelRaw)
  readonly property int atlantisSeed: Atlantis.atlantisSeed(atlantisSeedRaw)
  readonly property bool atlantisWaterOn: Atlantis.atlantisWaterOn(atlantisWaterOnRaw)
  readonly property bool atlantisSeabedOn: Atlantis.atlantisSeabedOn(atlantisSeabedOnRaw)
  readonly property bool atlantisBubblesOn: Atlantis.atlantisBubblesOn(atlantisBubblesOnRaw)
  readonly property int atlantisWaveAmplitude: Atlantis.atlantisWaveAmplitude(atlantisWaveAmplitudeRaw)
  readonly property real atlantisWaveSpeed: Atlantis.atlantisWaveSpeed(atlantisWaveSpeedRaw)
  readonly property int atlantisWaterQuality: Atlantis.atlantisWaterQuality(atlantisWaterQualityRaw)
  readonly property bool atlantisBreachOn: Atlantis.atlantisBreachOn(atlantisBreachOnRaw)
  readonly property int atlantisBreachRate: Atlantis.atlantisBreachRate(atlantisBreachRateRaw)
  // Swell bound the fish ceiling reserves, computed at full shake
  // (disturbance 1), so crests stay below the ceiling.
  readonly property real atlantisWaveColumn: interior.interiorHalfHeight * 2 * atlantisWaterLevel / 100
  readonly property real waveAmpBound: WaterDynamics.waveAmplitudeBound(WaterDynamics.swellAmp(WaterDynamics.waveAmplitudeTotal(interior.atlantisWaveColumn, atlantisWaveAmplitude), interior.atlantisWaveColumn, 1))
  // Species pool: path + swim clip per species, relative to contents/.
  readonly property var atlantisFishPool: Atlantis.FISH_POOL
  // Mirror copy: it reads the original's live angle and adds no light.
  readonly property bool isMirrorCopy: spinCopyAngle >= 0
  // Fade for this block's materials: the copy rides the floor strength, the
  // original stays 1.
  readonly property real mirrorOpacity: isMirrorCopy ? mirrorStrength : 1
  // Live spin angle of the active source: the floor mirror copies it, so both
  // turn in phase.
  readonly property real spinAngle: modelActive ? (modelBranch.loaderItem !== null ? modelBranch.loaderItem.spinAngle : 0) : imageActive ? imageBranch.spinY : atlantisActive ? 0 : modelBranch.spinY

  // --- Resolved: placement (anchors, offsets, fit) ---
  readonly property int anchorXResolved: Constants.interiorAnchorX(anchorXRaw)
  readonly property int anchorYResolved: Constants.interiorAnchorY(anchorYRaw)
  readonly property int unitsX: Constants.interiorOffsetUnits(offsetXUnitsRaw)
  readonly property int unitsY: Constants.interiorOffsetUnits(offsetYUnitsRaw)
  readonly property int facingResolved: Constants.interiorImageFacing(facingRaw)
  readonly property int sideResolved: Constants.interiorSide(sideRaw)
  // KConfigXT hands QColor objects (a color-typed binding coerces them); only
  // a hand-edited kwinrc brings a string, which the resolver validates.
  readonly property color colorResolved: typeof colorRaw === "string" ? Constants.interiorColor(colorRaw) : colorRaw === null || colorRaw === undefined ? Constants.INTERIOR_COLOR_DEFAULT : colorRaw
  readonly property real scaleMult: Constants.modelScale(modelScaleRaw)
  readonly property int frameResolved: Constants.interiorFrame(frameRaw)
  readonly property bool viewFrame: frameResolved === Constants.InteriorFrame.View
  // Fixed: rides the solid's local axes; only InteriorSpin rotates it.
  readonly property bool fixedFrame: frameResolved === Constants.InteriorFrame.Fixed

  // Interior half height: the sphere keeps its content in the equatorial band
  // (globeGeometry.js owns the height, R*(1 - GlobeCapShare/100)), every other
  // shape between its cap planes. Sized content (fit, offsets, wave column)
  // reads this, never the ball radius; the caps, the floor plate and the
  // mirror keep wallHalfHeight.
  readonly property real interiorHalfHeight: solid.globeActive ? GlobeGeo.globeBandHalfHeight(solid.globeRadius, solid.globeCapShareResolved) : solid.wallHalfHeight

  // Auto-fit: 60 % of the inner height times ModelScale, shared by file,
  // image and preset. Built-in meshes span 100 units, so unitScale = fit/100.
  readonly property real fit: Constants.INTERIOR_FIT * interior.interiorHalfHeight * 2 * scaleMult
  readonly property real unitScale: fit / 100

  // Inner volume: halfY is the interior half height (the band edge on the
  // sphere); halfX is the nearest wall along local X (the sheet has none, so
  // half its face).
  readonly property real halfY: interior.interiorHalfHeight
  readonly property real halfX: solid.isSheet ? solid.faceSize.width / 2 : solid.wallRadius
  readonly property real offX: Constants.interiorOffsetPx(offsetXRaw, unitsX, halfX)
  readonly property real offY: Constants.interiorOffsetPx(offsetYRaw, unitsY, halfY)

  // Image footprint: Contain in the fit height, never wider than the volume.
  // A Texture carries no size, so the probe gives the decoded size (1x1 until
  // it decodes).
  readonly property size imageFitSize: {
    if (!interior.imageActive) {
      return Qt.size(0, 0);
    }
    const w = imageBranch.probeReady ? imageBranch.probeW : 1;
    const h = imageBranch.probeReady ? imageBranch.probeH : 1;
    const s = Placement.imageFitSize(interior.fit, interior.halfX, w, h);
    return Qt.size(s.width, s.height);
  }

  // Half-extents the anchor inset subtracts from the walls: the torus spans
  // the fit, the file model reports its post-fit bounds, the image its
  // Contain size (0 while pending keeps the anchor centered).
  readonly property real objHalfX: Placement.objHalf(interior.presetActive, interior.fit, interior.imageActive, interior.imageFitSize.width, modelBranch.loaderItem !== null ? modelBranch.loaderItem.xExtent : 0)
  readonly property real objHalfY: Placement.objHalf(interior.presetActive, interior.fit, interior.imageActive, interior.imageFitSize.height, modelBranch.loaderItem !== null ? modelBranch.loaderItem.yExtent : 0)
  // Half-depth on the front axis: the file model reports its post-fit Z
  // extent, so a Front park clears the face plane by its real depth; presets
  // and the image keep fit/2.
  readonly property real objHalfZ: modelBranch.loaderItem !== null ? modelBranch.loaderItem.zExtent / 2 : fit / 2
  // Anchor base + signed offset in the frame's axes; the depth comes from
  // interiorZ (a sheet parks one gap off its plane). Star objects park on the
  // panel node distance, so a Front object lands in front of the panel.
  readonly property real facePlaneDistance: solid.isStar ? solid.starPanelRadius : solid.wallRadius
  readonly property vector3d placement: Qt.vector3d(Constants.interiorAnchorXOffset(anchorXResolved, halfX, objHalfX) + offX, Constants.interiorAnchorYOffset(anchorYResolved, halfY, objHalfY) + offY, Constants.interiorZ(sideResolved, solid.isSheet, interior.facePlaneDistance, solid.sheetGap, objHalfZ))
  // Placement azimuth of the current face (-1 mid-sync answers 0): every star
  // panel is symmetric about its aim azimuth, so a front-parked object rides
  // the panel node. The view frame needs no extra rotation.
  readonly property real frontAzimuth: solid.currentFaceIndex >= 0 ? solid.faceAzimuth(solid.currentFaceIndex) : 0
  // View frame turns the placement by the camera quaternion (fixed on
  // screen); the fixed frame keeps the solid's axes.
  position: {
    // Atlantis owns the inner volume: anchors, offsets, frame and side never
    // move it, so the sheets and the school share one identity frame.
    if (interior.atlantisActive) {
      return Qt.vector3d(0, 0, 0);
    }
    if (viewFrame) {
      return solid.interiorCameraRotation.times(placement);
    }
    // Fixed: not even the front-park azimuth turns.
    if (fixedFrame || solid.isSheet || sideResolved !== Constants.InteriorSide.Front) {
      return placement;
    }
    const turn = Qt.matrix4x4();
    turn.rotate(frontAzimuth, Qt.vector3d(0, 1, 0));
    return turn.times(placement);
  }
  // Source Off hides the whole subtree, light included.
  visible: interiorActive

  // Debug HUD field: source + the view-frame flag.
  readonly property string summary: {
    if (!interior.interiorActive) {
      return "off";
    }
    let kind = interior.atlantisActive ? "atlantis" : interior.modelActive ? "model" : interior.imageActive ? "img" : interior.presetActive ? "preset:torus" : "off";
    if (interior.viewFrame) {
      kind += " view";
    }
    if (interior.fixedFrame) {
      kind += " quiet";
    }
    if (interior.presetActive && interior.spin) {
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
    visible: interior.interiorActive && !interior.isMirrorCopy
    eulerRotation: Qt.vector3d(interior.lightPitch, interior.lightYaw, 0)
    color: "#ffffff"
    brightness: 0.9
    castsShadow: false
  }

  // --- Model branch (own file): user .glb holder + preset torus ----------
  InteriorModelBranch {
    id: modelBranch
    modelActive: interior.modelActive
    screenVisible: interior.screenVisible
    sceneParent: interior
    modelSource: interior.modelSource
    modelClip: Constants.modelClip(interior.modelClipRaw)
    fitHeight: interior.fit
    fitWidth: 2 * interior.halfX
    fitDepth: 2 * interior.halfX
    cameraRotation: interior.solid.interiorCameraRotation
    viewFrame: interior.viewFrame
    spin: interior.spin
    spinCopyAngle: interior.spinCopyAngle
    playback: interior.modelPlayback
    mirrorCopy: interior.isMirrorCopy
    mirrorOpacity: interior.mirrorOpacity
    presetActive: interior.presetActive
    unitScale: interior.unitScale
    presetMaterial: interiorMaterials.preset
  }

  // Cube reads the holder for the debug overlay.
  property alias modelLoaderItem: modelBranch.loaderItem

  // --- Image branch (own file): billboard card + probe + texture -----------
  InteriorImageBranch {
    id: imageBranch
    imageActive: interior.imageActive
    screenVisible: interior.screenVisible
    imageSource: interior.imageSource
    fitWidth: interior.imageFitSize.width
    fitHeight: interior.imageFitSize.height
    fixedFrame: interior.fixedFrame
    facing: interior.facingResolved
    cameraRotation: interior.solid.interiorCameraRotation
    spin: interior.spin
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

  // Atlantis aquarium: N fish swimming inside the solid.
  Aquarium {
    id: aquarium
    solid: interior.solid
    fishCount: interior.atlantisFishCount
    fishSize: interior.atlantisFishSize
    fishSpeed: interior.atlantisFishSpeed
    seed: interior.atlantisSeed
    waterLevel: interior.atlantisWaterLevel
    active: interior.atlantisWarm && interior.atlantisReady && interior.atlantisFishOn
    lowQuality: interior.lowQuality
    fishPool: interior.atlantisFishPool
    followAquarium: interior.atlantisSwimSource
    mirrorStrength: interior.mirrorOpacity
    waveAmpBound: interior.waveAmpBound
    breachOn: interior.atlantisBreachOn
    breachRate: interior.atlantisBreachRate
    splashTarget: atlantisBubbles
    disturbance: interior.disturbance
  }

  // Atlantis water layer: flat sheet at the water level inside the solid.
  AtlantisWater {
    id: atlantisWater
    solid: interior.solid
    waterOn: interior.atlantisWarm && interior.atlantisReady && interior.atlantisWaterOn
    waterLevel: interior.atlantisWaterLevel
    waterOpacity: interior.atlantisWaterOpacity
    mirrorStrength: interior.mirrorOpacity
    waveAmplitudePct: interior.atlantisWaveAmplitude
    waveSpeed: interior.atlantisWaveSpeed
    waterQuality: interior.atlantisWaterQuality
    disturbance: interior.disturbance
  }

  // Atlantis seabed: sand-textured disc just above the bottom cap plane.
  AtlantisSeabed {
    id: atlantisSeabed
    solid: interior.solid
    seabedOn: interior.atlantisWarm && interior.atlantisReady && interior.atlantisSeabedOn
    mirrorStrength: interior.mirrorOpacity
    reliefSeed: interior.atlantisSeed
  }

  // Static grass, rocks and corals on the sand (no clock); the mirror copy
  // rebuilds the same seeded plan.
  AtlantisFlora {
    id: atlantisFlora
    solid: interior.solid
    floraOn: interior.atlantisWarm && interior.atlantisReady && interior.atlantisSeabedOn
    seed: interior.atlantisSeed
    mirrorCopy: interior.isMirrorCopy
    mirrorStrength: interior.mirrorOpacity
  }

  // Atlantis bubbles: small spheres rising from the seabed.
  AtlantisBubbles {
    id: atlantisBubbles
    solid: interior.solid
    bubblesOn: interior.atlantisWarm && interior.atlantisReady && interior.atlantisBubblesOn
    waterLevel: interior.atlantisWaterLevel
    fishSize: interior.atlantisFishSize
    seed: interior.atlantisSeed
    mirrorCopy: interior.isMirrorCopy
    mirrorStrength: interior.mirrorOpacity
  }

  // --- Runtime: disturbance gate, swim clock, debug ---
  // Rising edge over the shake gate: a bubble burst from the sand; the mirror
  // copy shows the leader's burst.
  readonly property bool disturbed: disturbance > 0.4
  onDisturbedChanged: {
    if (interior.disturbed) {
      atlantisBubbles.burst(Math.round(4 + 8 * interior.disturbance));
    }
  }

  // Clock gate: it runs only while something moves (school, swell, bubbles, a
  // live clip).
  readonly property bool animatedWork: {
    if (!interior.interiorActive || !interior.screenVisible || !interior.sceneActive) {
      return false;
    }
    // The snow falls every frame.
    if (interior.christmasActive) {
      return true;
    }
    if (aquarium.simulating) {
      return true;
    }
    if (atlantisBubbles.bubblesOn || atlantisWater.waterOn) {
      return true;
    }
    const model = modelBranch.loaderItem;
    return model !== null && model.playback && model.pairCount > 0;
  }
  // Christmas snow globe: static props, snow and lights on the interior clock
  // (no own timers); same volume gate as the aquarium.
  ChristmasScene {
    id: christmasScene
    solid: interior.solid
    active: interior.christmasActive && interior.screenVisible
    seed: interior.christmasSeed
    trees: interior.christmasTrees
    gifts: interior.christmasGifts
    snowmanOn: interior.christmasSnowman
    santaOn: interior.christmasSanta
    lightsOn: interior.christmasLights
    groundOn: interior.christmasGround
    snowDensity: interior.christmasSnow
    lowQuality: interior.lowQuality
    lightMode: interior.christmasLightMode
    disturbance: interior.disturbance
    mirrorCopy: interior.isMirrorCopy
    mirrorStrength: interior.mirrorOpacity
  }

  // One clock: swim, glTF clips, bubbles (20 Hz) and water (30 Hz) share its
  // phases; hidden screens freeze it. The flora is static.
  property int clockPhase: 0
  // Test hook: vary or pause the clock against KWin's irregular pacing.
  property real clockInterval: 16
  // More than seven fish double the interval: every tick writes every joint
  // of every fish.
  onAtlantisFishCountRawChanged: interior.updateClock()
  function updateClock() {
    interior.clockInterval = Atlantis.atlantisFishCount(interior.atlantisFishCountRaw) > 7 ? 33 : 16;
  }
  property bool debugDump: false
  // Aquarium line of the DebugOverlay HUD (filled by the dump below).
  property string debugAquariumText: ""
  property real lastTickMs: 0
  function tickAll() {
    interior.clockPhase++;
    const p = interior.clockPhase;
    const now = Date.now();
    const rdt = interior.lastTickMs === 0 ? 0.016 : Math.min(0.10, Math.max(0.001, (now - interior.lastTickMs) / 1000));
    interior.lastTickMs = now;
    // LOD: far states halve the cadence. A skipped pass still gets the real
    // elapsed time, so the school keeps its px/s.
    const level = interior.detailLevel;
    const stride = level >= 2 ? 2 : 1;
    const swimEvery = (aquarium.fishCount > 12 ? 2 : 1) * stride;
    if (p % swimEvery === 0 && aquarium.simulating) {
      aquarium.step(rdt * swimEvery);
    }
    // A stride-skip tick skips the clip loop too: no joint write on a skipped
    // swim pass.
    const skipClips = stride > 1 && p % stride !== 0;
    if (!skipClips) {
      const models = aquarium.fishModels;
      for (let i = 0; i < models.length; i++) {
        const m = models[i];
        if (m && m.playback && m.pairCount > 0) {
          m.tick(rdt * stride);
        }
      }
    }
    if (modelBranch.loaderItem !== null && modelBranch.loaderItem.playback) {
      modelBranch.loaderItem.tick(rdt);
    }
    const bubbleEvery = level >= 1 ? 4 : 3;
    const waterEvery = level >= 1 ? 4 : 2;
    if (atlantisBubbles.bubblesOn && p % (bubbleEvery * stride) === 0) {
      atlantisBubbles.tick(rdt * bubbleEvery * stride);
    }
    if (atlantisWater.waterOn && p % (waterEvery * stride) === 0) {
      atlantisWater.tickWater(rdt * waterEvery * stride);
    }
    if (interior.christmasActive) {
      christmasScene.snowTick(rdt);
      christmasScene.tickLights(rdt);
    }
  }
  // Periodic diagnostic dump (DebugOverlay).
  Timer {
    interval: 5000
    repeat: true
    running: interior.debugDump && interior.atlantisActive
    onTriggered: {
      const aq = interior.aquariumBlock;
      let sx = 0, sz = 0, parked = 0;
      const n = Math.max(1, aq.fishState.length);
      for (const f of aq.fishState) {
        sx += f.position.x;
        sz += f.position.z;
      }
      let vx = 0, vz = 0;
      for (const f of aq.fishState) {
        vx += (f.position.x - sx / n) * (f.position.x - sx / n);
        vz += (f.position.z - sz / n) * (f.position.z - sz / n);
        const v = Math.sqrt(f.velocity.x * f.velocity.x + f.velocity.y * f.velocity.y + f.velocity.z * f.velocity.z);
        if (v < 0.4) {
          parked++;
        }
      }
      interior.debugAquariumText = "fish=" + aq.fishState.length + " parked=" + parked + " spread=" + (Math.sqrt((vx + vz) / (2 * n)) / Math.max(1, interior.solid.wallRadius)).toFixed(2) + " dt=" + aq.dtLast.toFixed(3) + "/" + aq.dtMax.toFixed(3) + " water=" + (atlantisWater.waterOn ? 1 : 0) + " mesh=" + (atlantisWater.mesh !== null ? 1 : 0) + " sand=" + (atlantisSeabed.visible ? 1 : 0) + " bub=" + atlantisBubbles.nodes.length + "/" + aq.fishModels.length + " d=" + interior.disturbance.toFixed(2);
    }
  }
  Timer {
    id: aquariumClock
    interval: interior.clockInterval
    running: interior.animatedWork
    repeat: true
    onTriggered: interior.tickAll()
  }
}
