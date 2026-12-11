/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Interior decorative object: exactly one source paints (InteriorSource);
// Off paints nothing. Raw kwinrc values resolve here before the paint;
// AssetUtils/Helpers stay behind Loaders. Solid geometry is READ only.

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/interiorPlacement.js" as Placement
import "../../domain/aquarium/atlantisConstants.js" as Atlantis
import "../../domain/christmas/christmasConstants.js" as Christmas
import "../../domain/aquarium/atlantisWater.js" as WaterDynamics
import "../aquarium"
import "../christmas"
import "../../scene/debug"

// qmllint: solid is Cube and the loader items concrete holders at runtime;
// the declared base types hide those members.
// qmllint disable missing-property

Node {
  id: interior

  // The solid this object decorates (read-only geometry source).
  required property Node solid

  // RAW config values (var, not typed: an unsaved null must not coerce past
  // the resolvers, the windowLayer contract).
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
  // Mirror copies freeze the clip pose (playback false on the holder): the
  // reflection never runs a second clip clock.
  property bool modelPlayback: true
  // Mirror copy input: the original's live angle (-1 = animate own spin).
  property real spinCopyAngle: -1
  // Mirror swim feed: FloorMirror binds the ORIGINAL Aquarium here so the
  // copy shares its transforms instead of simulating a second school.
  property var atlantisSwimSource: null
  // Screen gate (ScreenView.drawOnThisScreen): hidden outputs run no clocks.
  property bool screenVisible: true
  // Effect gate (ScreenView.effect.visible): with the cube closed the
  // aquarium stays BUILT but runs no simulation: no joint writes, no
  // bubbles, no water behind an invisible scene.
  property bool sceneActive: false
  // Opening gate (ScreenView.openSettled): the aquarium builds only once
  // the camera has finished travelling, so the opening transition stays
  // smooth and the tank appears on the settled cube.
  property bool openSettled: true
  // Camera distance in solid radii (ScreenView binds camera.radius /
  // safeViewRadius; 1 = touching the solid, 8 = far limit). The aquarium's
  // LOD keys on it; the cube itself (faces, caps, hull) is never reduced.
  property real viewRatio: 1
  // Extra LOD step for the floor reflection: the mirrored copy runs a
  // coarser cadence than the leader.
  property int lodBias: 0
  readonly property int detailLevel: Math.min(2, (interior.viewRatio <= 2.5 ? 0 : interior.viewRatio <= 6 ? 1 : 2) + interior.lodBias)
  // Fast-spin disturbance 0..1 (ScreenView -> Cube -> here): the aquarium
  // boosts cruise, jumps and shakes water/bubbles; a slow drag never
  // reaches the gate (atlantisConstants.spinDisturbance).
  property real disturbance: 0
  // The live aquarium block (FloorMirror reads it as the swim leader).
  readonly property var aquariumBlock: aquarium
  // Mirror fade input: FloorMirror binds its live strength here so the
  // copy's materials fade with the reflection (the original keeps 1).
  property real mirrorStrength: 1
  property var colorRaw: null
  property var lightYawRaw: null
  property var lightPitchRaw: null
  // Atlantis aquarium raw kwinrc values (resolved defensively below).
  // LowQuality: simple shapes instead of the bundled .glb meshes.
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
  // Christmas snow globe raw kwinrc values (resolved defensively below).
  property var christmasTreesRaw: null
  property var christmasGiftsRaw: null
  property var christmasSnowRaw: null
  property var christmasSnowmanRaw: null
  property var christmasSantaRaw: null
  property var christmasLightsRaw: null
  property var christmasGroundRaw: null
  property var christmasSeedRaw: null
  property var christmasLightModeRaw: null

  // Exactly one source is active, chosen by InteriorSource: the KCM combo
  // and its stacked pages share these indexes; inactive sources keep their
  // values stored but never paint.
  readonly property int sourceResolved: Constants.interiorSource(sourceRaw)
  // Included example override: a picked example replaces the manual file;
  // None answers "". Paths are relative to contents/ and this caller
  // resolves "../../../" + path (the panorama pattern).
  readonly property string examplePath: Constants.examplePath(Constants.modelExample(modelExampleRaw))
  readonly property string exampleSource: examplePath.length > 0 ? Qt.resolvedUrl("../../../" + examplePath) : ""
  readonly property string modelSource: exampleSource.length > 0 ? exampleSource : Constants.modelSource(modelFile)
  readonly property bool modelActive: sourceResolved === Constants.InteriorSource.Model && modelSource.length > 0
  // Model source with nothing to paint (empty ModelFile AND example None):
  // warn once per holder; the flag resets when a source comes back. KWin
  // recreates the view per activation, so the warn repeats per activation.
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
  Component.onCompleted: {
    interior.checkEmptyModelSource();
    interior.checkAtlantisVolume();
    interior.checkImageSource();
    interior.updateClock();
  }
  // Atlantis volume warn: once per holder while Atlantis encloses no
  // volume; resets when a valid volume returns. The mirror copy stays
  // silent (the original owns the warn).
  property bool atlantisVolumeWarned: false
  function checkAtlantisVolume() {
    if (Atlantis.atlantisVolumeOk(interior.solid.faceCount, interior.solid.isSheet)) {
      interior.atlantisVolumeWarned = false;
      return;
    }
    // faceCount 0 is the desktop model mid-sync, not "too few desktops":
    // only a settled count below 3 is a real miss.
    if (interior.solid.faceCount < 1) {
      return;
    }
    if (interior.sourceResolved === Constants.InteriorSource.Atlantis && !interior.isMirrorCopy && !interior.atlantisVolumeWarned) {
      interior.atlantisVolumeWarned = true;
      console.warn("kube-effect: Atlantis needs at least 3 desktops (polygon); nothing paints");
    }
  }
  readonly property string imageSource: Constants.interiorImageSource(image)
  readonly property bool imageActive: sourceResolved === Constants.InteriorSource.Image && !modelActive && imageSource.length > 0
  // Image selected with no usable file (empty field, relative path, remote
  // URL): the cube stays empty and nothing else explains it.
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
  // Atlantis paints inside any closed solid with 3 or more desktops (the
  // volume gate); the flat sheet paints nothing. Every child and
  // the swim Timer gate on this flag (the mirror copy inherits it).
  readonly property bool atlantisActive: sourceResolved === Constants.InteriorSource.Atlantis && Atlantis.atlantisVolumeOk(solid.faceCount, solid.isSheet)
  // Christmas: the same closed-volume gate as the aquarium (the flat sheet
  // and a 1-2 desktop drum paint nothing).
  readonly property bool christmasActive: sourceResolved === Constants.InteriorSource.Christmas && Atlantis.atlantisVolumeOk(solid.faceCount, solid.isSheet)
  // Heavy Atlantis children (one RuntimeLoader per fish/plant) build only
  // where they can paint: Atlantis source, a closed volume (>= 3 desktops)
  // and a visible screen; the load-time preload pays the .glb parse.
  readonly property bool atlantisWarm: sourceResolved === Constants.InteriorSource.Atlantis && Atlantis.atlantisVolumeOk(solid.faceCount, solid.isSheet) && interior.screenVisible
  property bool atlantisReady: false
  Timer {
    interval: 120
    repeat: false
    running: interior.atlantisWarm && interior.openSettled
    onTriggered: interior.atlantisReady = true
  }
  readonly property bool interiorActive: modelActive || imageActive || presetActive || atlantisActive || christmasActive
  // Christmas resolved knobs (defensive resolvers, garbage -> schema default).
  readonly property int christmasTrees: Christmas.christmasTrees(christmasTreesRaw)
  readonly property int christmasGifts: Christmas.christmasGifts(christmasGiftsRaw)
  readonly property int christmasSnow: Christmas.christmasSnow(christmasSnowRaw)
  readonly property bool christmasSnowman: Christmas.christmasSnowman(christmasSnowmanRaw)
  readonly property bool christmasSanta: Christmas.christmasSanta(christmasSantaRaw)
  readonly property bool christmasLights: Christmas.christmasLights(christmasLightsRaw)
  readonly property bool christmasGround: Christmas.christmasGround(christmasGroundRaw)
  readonly property int christmasSeed: Christmas.christmasSeed(christmasSeedRaw)
  readonly property int christmasLightMode: Christmas.christmasLightMode(christmasLightModeRaw)
  // Atlantis resolved knobs (defensive resolvers, garbage -> schema default).
  readonly property bool lowQuality: interior.lowQualityRaw !== false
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
  // Swell bound the fish ceiling reserves: the bound includes the FULL
  // shake add-on (disturbance = 1), so crests stay under the fish ceiling
  // while the tank is shaken.
  readonly property real atlantisWaveColumn: solid.faceSize.height * atlantisWaterLevel / 100
  readonly property real waveAmpBound: WaterDynamics.waveAmplitudeBound(WaterDynamics.swellAmp(WaterDynamics.waveAmplitudeTotal(interior.atlantisWaveColumn, atlantisWaveAmplitude), interior.atlantisWaveColumn, 1))
  // Species pool (path + swim clip name per species, relative to contents/;
  // resolved in Aquarium as "../../../" + path): 9 species, the schema cap is 40.
  readonly property var atlantisFishPool: Atlantis.FISH_POOL
  // A mirror copy reads the original's live angle and emits no light of its
  // own: the scene's existing lights light the reflection (a second light
  // would over-light the real objects too).
  readonly property bool isMirrorCopy: spinCopyAngle >= 0
  // Effective mirror fade for this block's materials: the copy rides the
  // floor strength, the original stays fully opaque (1).
  readonly property real mirrorOpacity: isMirrorCopy ? mirrorStrength : 1
  // Live spin angle of the ACTIVE source: the floor mirror binds its copy to
  // this so both turn in phase (one clock, never two drifting animations).
  readonly property real spinAngle: modelActive ? (modelLoaderItem !== null ? modelLoaderItem.spinAngle : 0) : imageActive ? imageSpin.eulerRotation.y : atlantisActive ? 0 : shapeSpin.eulerRotation.y

  // Resolved knobs (core.js).
  readonly property int anchorXResolved: Constants.interiorAnchorX(anchorXRaw)
  readonly property int anchorYResolved: Constants.interiorAnchorY(anchorYRaw)
  readonly property int unitsX: Constants.interiorOffsetUnits(offsetXUnitsRaw)
  readonly property int unitsY: Constants.interiorOffsetUnits(offsetYUnitsRaw)
  readonly property int facingResolved: Constants.interiorImageFacing(facingRaw)
  readonly property int sideResolved: Constants.interiorSide(sideRaw)
  // Color entries arrive as QColor objects from KConfigXT (the CapColor
  // pattern: QML coerces them through a color-typed binding). Only a
  // hand-edited kwinrc brings a string, and the resolver validates those.
  readonly property color colorResolved: typeof colorRaw === "string" ? Constants.interiorColor(colorRaw) : colorRaw === null || colorRaw === undefined ? Constants.INTERIOR_COLOR_DEFAULT : colorRaw
  readonly property real scaleMult: Constants.modelScale(modelScaleRaw)
  readonly property int frameResolved: Constants.interiorFrame(frameRaw)
  readonly property bool viewFrame: frameResolved === Constants.InteriorFrame.View
  // Fixed: welded to the solid's local axes, no camera-follow; the only
  // rotation is InteriorSpin.
  readonly property bool fixedFrame: frameResolved === Constants.InteriorFrame.Fixed

  // Auto-fit: 60 % of the inner height times ModelScale (one size pipeline
  // for file, image and preset). Built-in meshes span 100 units, so
  // unitScale (fit/100) turns that span into px.
  readonly property real fit: Constants.INTERIOR_FIT * solid.faceSize.height * scaleMult
  readonly property real unitScale: fit / 100

  // Inner volume: halfY are the cap planes (+/-H/2, drawn or not); halfX is
  // the nearest inner wall along local X (apothem, drum R, or W/2 on sheet).
  readonly property real halfY: solid.faceSize.height / 2
  readonly property real halfX: solid.isSheet ? solid.faceSize.width / 2 : solid.cylinderActive ? solid.cylinderRadius : solid.faceDistance
  readonly property real offX: Constants.interiorOffsetPx(offsetXRaw, unitsX, halfX)
  readonly property real offY: Constants.interiorOffsetPx(offsetYRaw, unitsY, halfY)

  // Image footprint: Contain in the fit height with the native aspect, never
  // wider than the volume. Texture exposes no size properties: the hidden
  // Image probe gives the DECODED size (implicit size, 1x1 seed at first).
  readonly property size imageFitSize: {
    if (!interior.imageActive) {
      return Qt.size(0, 0);
    }
    const w = imageReader.status === Image.Ready ? imageReader.implicitWidth : 1;
    const h = imageReader.status === Image.Ready ? imageReader.implicitHeight : 1;
    const s = Placement.imageFitSize(interior.fit, interior.halfX, w, h);
    return Qt.size(s.width, s.height);
  }

  // Half-extents the anchor inset subtracts from the walls: the torus spans
  // exactly the fit, the file model reports its post-fit bounds and the
  // image its Contain size (0 while pending keeps the anchor centered).
  readonly property real objHalfX: Placement.objHalf(interior.presetActive, interior.fit, interior.imageActive, interior.imageFitSize.width, interior.modelLoaderItem !== null ? interior.modelLoaderItem.xExtent : 0)
  readonly property real objHalfY: Placement.objHalf(interior.presetActive, interior.fit, interior.imageActive, interior.imageFitSize.height, interior.modelLoaderItem !== null ? interior.modelLoaderItem.yExtent : 0)
  // Half-depth along the front axis: the file model reports its post-fit Z
  // extent, so a Front park clears the face plane by its real depth; presets
  // and the image keep fit/2 (rest-pose measure, no spin/clip sweep).
  readonly property real objHalfZ: interior.modelLoaderItem !== null ? interior.modelLoaderItem.zExtent / 2 : fit / 2
  // One object: anchor base + signed offset in the FRAME's axes; depth
  // comes from interiorZ (sheet: one gap off the plane, never coplanar;
  // solid: centered under Auto/Behind, Front parks in front of the face).
  readonly property vector3d placement: Qt.vector3d(Constants.interiorAnchorXOffset(anchorXResolved, halfX, objHalfX) + offX, Constants.interiorAnchorYOffset(anchorYResolved, halfY, objHalfY) + offY, Constants.interiorZ(sideResolved, solid.isSheet, solid.faceDistance, solid.sheetGap, objHalfZ))
  // Azimuth of the aimed face (-1 mid-sync answers 0): in the SOLID frame a
  // front-parked object rides the CURRENT face, not slot 0. The VIEW frame
  // needs no extra rotation (the camera quaternion maps +Z to the viewer).
  readonly property real frontAzimuth: solid.currentFaceIndex >= 0 ? solid.faceAzimuth(solid.currentFaceIndex) : 0
  // View frame rides the placement through the camera quaternion (fixed on
  // screen); Solid keeps the solid's axes (it turns with the cube). The
  // root keeps identity rotation; each source applies its own pose.
  position: {
    // Atlantis owns the whole inner volume: anchors/offsets/frame/side never
    // move it, so the sheets and the school share ONE identity frame (and
    // the mirror copy flips about the floor plane exactly).
    if (interior.atlantisActive) {
      return Qt.vector3d(0, 0, 0);
    }
    if (viewFrame) {
      return solid.interiorCameraRotation.times(placement);
    }
    // Fixed welds the raw placement: not even the front-park azimuth turns.
    if (fixedFrame || solid.isSheet || sideResolved !== Constants.InteriorSide.Front) {
      return placement;
    }
    const turn = Qt.matrix4x4();
    turn.rotate(frontAzimuth, Qt.vector3d(0, 1, 0));
    return turn.times(placement);
  }
  // One switch: source Off hides the whole subtree, light included: the
  // render tree is the bare solid.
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

  // The single interior light (only presets and the file model use lit
  // materials; faces and the image stay NoLighting). Yaw sweeps the full
  // circle, pitch the overhead-to-below band; garbage answers the defaults.
  readonly property real lightYaw: Constants.interiorLightAngle(lightYawRaw, 20, -180, 180)
  readonly property real lightPitch: Constants.interiorLightAngle(lightPitchRaw, -35, -90, 90)
  DirectionalLight {
    visible: interior.interiorActive && !interior.isMirrorCopy
    eulerRotation: Qt.vector3d(interior.lightPitch, interior.lightYaw, 0)
    color: "#ffffff"
    brightness: 0.9
    castsShadow: false
  }

  // One failure message per activation, shared by every holder: the fix
  // is named once and the journal does not fill.
  property bool modelWarned: false
  function noteModelFailure(reason) {
    if (interior.modelWarned) {
      return;
    }
    interior.modelWarned = true;
    const text = String(reason);
    if (text.indexOf("Unsupported") >= 0) {
      console.warn("kube-effect: no .glb can be read: install assimp (optional dependency of qt6-quick3d): Arch \"sudo pacman -S assimp\", Fedora \"sudo dnf install assimp\", Debian/Ubuntu \"sudo apt install libassimp5\", openSUSE \"sudo zypper install libassimp5\"; otherwise use LowQuality or a sprite source.");
    } else {
      console.warn("kube-effect: interior model failed (" + text + "); the interior stays empty");
    }
  }

  // User file model: the holder hangs its Node subtree into the scene
  // through Object3D.parent. Loader.Ready can hand a transient null item
  // (guard); zero extents keep the anchors centered until bounds are valid.
  Loader {
    id: modelLoader
    // Hidden outputs load no model (screenVisible follows ScreenView's gate).
    active: interior.modelActive && interior.screenVisible
    source: "../../scene/model/InteriorModel.qml"
    onLoaded: {
      item.sceneParent = Qt.binding(() => interior);
      item.warningSink = Qt.binding(() => interior);
      item.modelFile = Qt.binding(() => interior.modelSource);
      item.clip = Qt.binding(() => Constants.modelClip(interior.modelClipRaw));
      item.fitHeight = Qt.binding(() => interior.fit);
      // Contain-fit limits: width/depth are the inner wall span (the
      // imageFitSize maxW convention); the mirror copy reads the SAME solid,
      // so it gets the SAME limits and the SAME fit.
      item.fitWidth = Qt.binding(() => 2 * interior.halfX);
      item.fitDepth = Qt.binding(() => 2 * interior.halfX);
      item.poseRotation = Qt.binding(() => interior.viewFrame ? interior.solid.interiorCameraRotation : Qt.quaternion(1, 0, 0, 0));
      item.spinActive = Qt.binding(() => interior.spin);
      item.spinCopyAngle = Qt.binding(() => interior.spinCopyAngle);
      item.playback = Qt.binding(() => interior.modelPlayback);
      item.mirrorCopy = Qt.binding(() => interior.isMirrorCopy);
      item.mirrorStrength = Qt.binding(() => interior.mirrorOpacity);
    }
  }
  readonly property var modelLoaderItem: modelLoader.status === Loader.Ready ? modelLoader.item : null

  // Preset: the ONE built-in shape, the torus (Helpers geometry behind a
  // Loader, #Cube fallback with a single warn).
  Node {
    id: shapePivot
    // View frame pose: the shape keeps the camera's orientation, so it
    // stands visually still while the cube turns behind it.
    rotation: interior.viewFrame ? interior.solid.interiorCameraRotation : Qt.quaternion(1, 0, 0, 0)
    visible: interior.presetActive
    // The spin lives in a SpinNode: a rotation binding on the same node
    // wins over the animation, so the spin needs an unbound node. Torus
    // bookkeeping sits here; Loader.Ready can hand a transient null item.
    readonly property var torusGeometry: torusLoader.status === Loader.Ready && torusLoader.item !== null ? torusLoader.item.mesh : null
    property bool torusWarned: false
    // The mesh holder is an Item (Loaders only load Items) so it lives
    // OUTSIDE the SpinNode's Node list. Helpers is isolated behind this
    // Loader: without it the torus falls back to #Cube with a single warn.
    Loader {
      id: torusLoader
      // Hidden outputs load no Helpers geometry either.
      active: interior.presetActive && interior.screenVisible
      source: "InteriorTorus.qml"
      // radius/tubeRadius keep the authored 40/10 defaults (100-unit span).
      onStatusChanged: {
        // Distinguish a broken holder from missing Helpers (one warn guard).
        if (status === Loader.Error && !shapePivot.torusWarned) {
          shapePivot.torusWarned = true;
          console.warn("kube-effect: torus mesh unavailable (QtQuick3D.Helpers missing or InteriorTorus.qml broken?); the torus preset falls back to a cube (status=" + status + ")");
        }
      }
    }
    SpinNode {
      id: shapeSpin
      spinning: interior.presetActive && interior.spin
      copyAngle: interior.spinCopyAngle
      // The authored ring lies on XZ, so it stands up with a 90 deg X
      // rotation. pickable false: clicks stay with the faces, never the
      // decoration.
      Model {
        source: shapePivot.torusGeometry === null ? "#Cube" : ""
        geometry: shapePivot.torusGeometry
        eulerRotation: Qt.vector3d(90, 0, 0)
        scale: Qt.vector3d(interior.unitScale, interior.unitScale, interior.unitScale)
        pickable: false
        materials: interiorPresetMaterial
      }
    }
  }

  // Interior 2D image: an unlit Blend #Rectangle (alpha PNGs stay
  // see-through). Facing is absolute, not frame-relative: Billboard =
  // normal to the camera; Rigid = the solid's own front (+Z at azimuth 0).
  Node {
    id: imagePivot
    visible: interior.imageActive && interior.screenVisible && interior.imageFitSize.width > 0
    // Fixed forces the billboard off too: nothing in the subtree ever
    // tracks the camera.
    rotation: !interior.fixedFrame && interior.facingResolved === Constants.InteriorImageFacing.Billboard ? interior.solid.interiorCameraRotation : Qt.quaternion(1, 0, 0, 0)
    // Spin rides every source: its own node inside the pose. Billboard
    // turns the card about the viewer's vertical axis (it faces away at
    // 90 deg, that IS the spin); Rigid spins in the solid's axes.
    SpinNode {
      id: imageSpin
      spinning: interior.imageActive && interior.spin
      copyAngle: interior.spinCopyAngle
      Model {
        source: "#Rectangle"
        scale: Qt.vector3d(interior.imageFitSize.width / 100, interior.imageFitSize.height / 100, 1)
        pickable: false
        materials: interiorImageMaterial
      }
    }
  }

  // Aspect probe: decodes the filtered source at 64 px wide; imageFitSize
  // reads only the ratio (the full-size Texture below is the visible map).
  // Probe and Texture load only while the Image source is active.
  Image {
    id: imageReader
    // Hidden outputs decode nothing: the probe follows the screen gate.
    source: interior.imageActive && interior.screenVisible ? interior.imageSource : ""
    sourceSize.width: 64
    visible: false
    // A 2D image that cannot be decoded leaves the cube empty with no clue;
    // say so once per source instead.
    onStatusChanged: {
      if (status === Image.Error && interior.imageActive && !interior.imageWarned) {
        interior.imageWarned = true;
        console.warn("kube-effect: 2D interior image failed to decode (" + interior.imageSource + "); the interior stays empty. Check the path in the KCM");
      }
    }
  }
  property bool imageWarned: false
  // A corrected path must be able to warn again.
  onImageChanged: interior.imageWarned = false

  Texture {
    id: imageTexture
    source: interior.imageActive && interior.screenVisible ? interior.imageSource : ""
  }

  PrincipledMaterial {
    id: interiorPresetMaterial
    baseColor: interior.colorResolved
    roughness: 0.5
    cullMode: Material.NoCulling
    // Mirror fade: the copy blends at the floor strength (the hull mirror
    // pattern); the original stays Opaque at opacity 1.
    alphaMode: interior.isMirrorCopy ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: interior.mirrorOpacity
  }

  PrincipledMaterial {
    id: interiorImageMaterial
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Blend
    baseColorMap: imageTexture
    // Mirror fade: already Blend; the copy's alpha rides the floor strength.
    opacity: interior.mirrorOpacity
  }

  // Atlantis aquarium: N real fish swimming inside the solid. It is created
  // and destroyed with active (Off paints nothing).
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
    screenVisible: interior.screenVisible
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
    screenVisible: interior.screenVisible
    reliefSeed: interior.atlantisSeed
  }

  // Atlantis seabed decoration: STATIC grass, rocks and corals on the sand
  // (no clock, the pieces never move; see atlantisFlora.js). The mirror
  // copy rebuilds the same seeded plan.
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

  // Rising edge over the shake gate: a short bubble burst from the sand.
  // The water retunes its swell from the same disturbance (no second edge
  // detector); the mirror copy shows the leader's same burst.
  readonly property bool disturbed: disturbance > 0.4
  onDisturbedChanged: {
    if (interior.disturbed) {
      atlantisBubbles.burst(Math.round(4 + 8 * interior.disturbance));
    }
  }

  // Animated work gate: the clock runs only while something actually moves
  // (school, water swell, bubbles, a live model clip). Static content and
  // hidden/closed/paused states cost the compositor nothing per tick.
  readonly property bool animatedWork: {
    if (!interior.interiorActive || !interior.screenVisible || !interior.sceneActive) {
      return false;
    }
    // Christmas: the falling snow is per-frame work of its own.
    if (interior.christmasActive) {
      return true;
    }
    if (aquarium.simulating) {
      return true;
    }
    if (atlantisBubbles.bubblesOn || atlantisWater.waterOn) {
      return true;
    }
    const model = interior.modelLoaderItem;
    return model !== null && model.playback && model.pairCount > 0;
  }
  // Christmas snow globe: static props plus snow and lights driven by the
  // interior clock (no own timers, no byte reads). Same volume gate as
  // the aquarium.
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

  // ONE aquarium clock (16 ms): swim (62.5 Hz, 31 Hz above 12 fish), glTF
  // clips, bubbles (20 Hz) and water (30 Hz) share phases; hidden screens
  // freeze everything. The flora is static and owns no clock.
  property int clockPhase: 0
  // Test hook: vary or pause the clock to exercise the integrators against
  // KWin's irregular pacing.
  property real clockInterval: 16
  // Eight-plus fish halve the clock: every tick writes every joint of
  // every fish, which the compositor pays before the eye notices.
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
    // LOD: far states halve the whole interior cadence. The swim pass gets
    // the REAL elapsed time (stride and headcount factor included), so a
    // skipped pass still moves the school at the same px/s.
    const level = interior.detailLevel;
    const stride = level >= 2 ? 2 : 1;
    const swimEvery = (aquarium.fishCount > 12 ? 2 : 1) * stride;
    if (p % swimEvery === 0 && aquarium.simulating) {
      aquarium.step(rdt * swimEvery);
    }
    // On a stride-skip tick the whole clip loop is skipped before it
    // starts: no fish pays a joint write on the tick the swim pass skipped.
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
    if (interior.modelLoaderItem !== null && interior.modelLoaderItem.playback) {
      interior.modelLoaderItem.tick(rdt);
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
  // Periodic diagnostic dump (DebugOverlay): what the real session is doing.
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
      interior.debugAquariumText = "fish=" + aq.fishState.length + " parked=" + parked + " spread=" + (Math.sqrt((vx + vz) / (2 * n)) / Math.max(1, interior.solid.faceDistance)).toFixed(2) + " dt=" + aq.dtLast.toFixed(3) + "/" + aq.dtMax.toFixed(3) + " water=" + (atlantisWater.waterOn ? 1 : 0) + " mesh=" + (atlantisWater.mesh !== null ? 1 : 0) + " sand=" + (atlantisSeabed.visible ? 1 : 0) + " bub=" + atlantisBubbles.nodes.length + "/" + aq.fishModels.length + " d=" + interior.disturbance.toFixed(2);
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
