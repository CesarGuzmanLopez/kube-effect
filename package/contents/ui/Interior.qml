/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Interior decorative object (file model, presets and
// positioning): ONE node hanging off the solid. Exactly one source is
// active, chosen by InteriorSource; inactive sources keep their values but
// never paint, and with the source Off the subtree paints NOTHING
// (virgin-cube parity). Raw kwinrc values arrive from ScreenView through
// Cube and are RESOLVED here (the resolver-is-the-first-contact rule):
// only valid enum indexes, local sources, clamped offsets and a
// schema-range scale ever reach the paint. Anchors place the object
// at the inner walls and the +/-H/2 cap planes; offsets move it from the
// anchor, signed, in percent of those spans or plain pixels. Frame Solid
// keeps everything in the solid's frame (the object turns with it); Frame
// View rides the camera orbit (the solid stands still in this scene, the
// CAMERA is what turns) so anchors and offsets read as the viewer's own
// left/right and up/down. QtQuick3D.AssetUtils lives ONLY in
// InteriorModel.qml and QtQuick3D.Helpers ONLY in InteriorTorus.qml, both
// behind Loader source URLs (isolation): without the modules just
// those Loaders fail. Presets are the Model built-ins (#Cube, #Sphere,
// #Cylinder, #Cone, #Rectangle: authored 100 units) plus the Helpers torus
// (fallback #Cube, warned once). This block only READS the solid's geometry
// and never feeds faceDistance/viewRadius/sheetGap (loop guard).

import QtQuick
import QtQuick3D

import "constants.js" as Constants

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
  // Mirror copy input: the original's live spin angle (-1 = animate own spin).
  property real spinCopyAngle: -1
  // Mirror fade input: FloorMirror binds its live strength here so the copy's
  // preset/image/model materials fade with the reflection. The original keeps
  // the default 1 (fully opaque).
  property real mirrorStrength: 1
  property var colorRaw: null
  property var lightYawRaw: null
  property var lightPitchRaw: null

  // Exactly one source is active, chosen by InteriorSource: the KCM combo
  // and its stacked pages share these indexes; inactive sources keep their
  // values stored but never paint.
  readonly property int sourceResolved: Constants.interiorSource(sourceRaw)
  // Included example override: a picked example (contents/examples/)
  // replaces the manual file; None answers "" and keeps the ModelFile
  // filter in charge. The PATH is validated (the examplePath table), not
  // the resolved URL: it is relative to contents/ and this ui/ caller
  // resolves "../" + path (the panorama pattern).
  readonly property string examplePath: Constants.examplePath(Constants.modelExample(modelExampleRaw))
  readonly property string exampleSource: examplePath.length > 0 ? Qt.resolvedUrl("../" + examplePath) : ""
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
  onSourceResolvedChanged: interior.checkEmptyModelSource()
  Component.onCompleted: interior.checkEmptyModelSource()
  readonly property string imageSource: Constants.interiorImageSource(image)
  readonly property bool imageActive: sourceResolved === Constants.InteriorSource.Image && !modelActive && imageSource.length > 0
  readonly property int preset: sourceResolved === Constants.InteriorSource.Shape ? Constants.interiorObject(objectRaw) : Constants.InteriorObject.Off
  readonly property bool presetActive: preset !== Constants.InteriorObject.Off
  readonly property bool interiorActive: modelActive || imageActive || presetActive
  // A mirror copy reads the original's live angle and emits no light of its
  // own: the scene's existing lights light the reflection (a second light
  // would over-light the real objects too).
  readonly property bool isMirrorCopy: spinCopyAngle >= 0
  // Effective mirror fade for this block's materials: the copy rides the
  // floor strength, the original stays fully opaque (1).
  readonly property real mirrorOpacity: isMirrorCopy ? mirrorStrength : 1
  // Live spin angle of the ACTIVE source: the floor mirror binds its copy to
  // this so both turn in phase (one clock, never two drifting animations).
  readonly property real spinAngle: modelActive ? (modelLoaderItem !== null ? modelLoaderItem.spinAngle : 0) : imageActive ? imageSpin.eulerRotation.y : shapeSpin.eulerRotation.y

  // Resolved knobs (constants.js).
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
  // Fixed (Quieto): welded to the solid's local axes, every camera-follow
  // forced off - the object stays completely still and the only rotation
  // is InteriorSpin.
  readonly property bool fixedFrame: frameResolved === Constants.InteriorFrame.Fixed

  // Auto-fit: the characteristic dimension is 60 % of the inner height,
  // ModelScale multiplies it (one size pipeline for file, image and preset).
  // The built-in meshes span 100 units (the face rectangle scales W/100):
  // fit/100 turns that span into px.
  readonly property real fit: Constants.INTERIOR_FIT * solid.faceSize.height * scaleMult
  readonly property real unitScale: fit / 100

  // Inner volume: halfY are the cap planes (+/-H/2, drawn or not); halfX is
  // the nearest inner wall along local X (apothem, drum R, or W/2 on sheet).
  readonly property real halfY: solid.faceSize.height / 2
  readonly property real halfX: solid.isSheet ? solid.faceSize.width / 2 : solid.cylinderActive ? solid.cylinderRadius : solid.faceDistance
  readonly property real offX: Constants.interiorOffsetPx(offsetXRaw, unitsX, halfX)
  readonly property real offY: Constants.interiorOffsetPx(offsetYRaw, unitsY, halfY)

  // Image footprint: Contain in the fit height with the native aspect, never
  // wider than the volume. QtQuick3D's Texture exposes NO size properties, so
  // the aspect comes from a hidden QtQuick Image reader (an Item inside the
  // Node, the Loader's own pattern: it never paints); undecoded keeps it
  // hidden, never stretched from a guessed square.
  readonly property size imageFitSize: {
    if (!interior.imageActive) {
      return Qt.size(0, 0);
    }
    if (imageReader.status !== Image.Ready) {
      return Qt.size(0, 0);
    }
    const w = imageReader.sourceSize.width;
    const h = imageReader.sourceSize.height;
    if (w <= 0 || h <= 0) {
      return Qt.size(0, 0);
    }
    let fitH = interior.fit;
    let fitW = fitH * w / h;
    const maxW = 2 * interior.halfX;
    if (maxW > 0 && fitW > maxW) {
      fitW = maxW;
      fitH = maxW * h / w;
    }
    return Qt.size(fitW, fitH);
  }

  // Half-extents the anchor inset subtracts from the walls: the built-ins
  // span exactly the fit, the file model reports its post-fit bounds and the
  // image its Contain size (0 while pending keeps the anchor centered).
  readonly property real objHalfX: interior.presetActive ? interior.fit * presetGirth.x / 2 : interior.imageActive ? interior.imageFitSize.width / 2 : interior.modelLoaderItem !== null ? interior.modelLoaderItem.xExtent / 2 : 0
  readonly property real objHalfY: interior.presetActive ? interior.fit * presetGirth.y / 2 : interior.imageActive ? interior.imageFitSize.height / 2 : interior.modelLoaderItem !== null ? interior.modelLoaderItem.yExtent / 2 : 0
  // Half-depth along the front axis: the file model reports its post-fit Z
  // extent, so a deep model parked in Front clears the face plane by its REAL
  // depth (the fit budget would swallow it). Presets and the image keep fit/2
  // (the built-ins span the fit, the card is flat); 0 while bounds pend.
  // Rest-pose measure: a spin (or a clip that exceeds the bounds) sweeps a
  // wider XZ silhouette, the limitation the presets already carry with fit/2.
  readonly property real objHalfZ: interior.modelLoaderItem !== null ? interior.modelLoaderItem.zExtent / 2 : fit / 2
  // Per-shape silhouette inside the 100-unit span: the cylinder/cone get a
  // slimmer body than their height, the torus spans the full circle upright.
  readonly property vector3d presetGirth: Qt.vector3d(preset === Constants.InteriorObject.Cylinder || preset === Constants.InteriorObject.Cone ? 0.6 : 1, 1, preset === Constants.InteriorObject.Cylinder || preset === Constants.InteriorObject.Cone ? 0.6 : 1)

  // One object: anchor base + offset, signed, in the FRAME's axes; the
  // depth along the front axis comes from interiorZ (sheet: one gap off
  // the plane, never coplanar; solid: centered under Auto/Behind, or
  // parked in front of the face plane under Front so the opaque rest
  // face cannot swallow it).
  readonly property vector3d placement: Qt.vector3d(Constants.interiorAnchorXOffset(anchorXResolved, halfX, objHalfX) + offX, Constants.interiorAnchorYOffset(anchorYResolved, halfY, objHalfY) + offY, Constants.interiorZ(sideResolved, solid.isSheet, solid.faceDistance, solid.sheetGap, objHalfZ))
  // The azimuth of the face the camera is aimed at (-1 mid-sync answers 0):
  // in the SOLID frame a front-parked object must ride the CURRENT face,
  // not slot 0, or it hides behind the cube whenever another desktop is
  // shown. The VIEW frame needs no extra rotation: the camera quaternion
  // already maps +Z toward the viewer.
  readonly property real frontAzimuth: solid.currentFaceIndex >= 0 ? solid.faceAzimuth(solid.currentFaceIndex) : 0
  // View frame: riding the placement through the camera quaternion keeps
  // the object at the viewer's own left/right and up/down (fixed on
  // screen); Solid leaves it in the solid's axes (it turns with the cube).
  // The root keeps identity rotation; each source applies its own pose.
  position: {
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
  // One switch: source Off hides the whole subtree, light included — the
  // virgin cube stays byte-for-byte in the render tree.
  visible: interiorActive

  // DebugOverlay field: source + the view-frame flag.
  readonly property string summary: {
    if (!interior.interiorActive) {
      return "off";
    }
    let kind = interior.modelActive ? "model" : interior.imageActive ? "img" : "preset:" + ["", "cube", "sphere", "cyl", "cone", "torus", "plane"][interior.preset];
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

  // The single interior light (presets and the file model are lit
  // PrincipledMaterial; faces and the image stay NoLighting, so nothing
  // else in the scene notices it exists). Its direction is configurable:
  // yaw sweeps the full circle, pitch only the sensible
  // overhead-to-below band; garbage answers the schema defaults.
  readonly property real lightYaw: Constants.interiorLightAngle(lightYawRaw, 20, -180, 180)
  readonly property real lightPitch: Constants.interiorLightAngle(lightPitchRaw, -35, -90, 90)
  DirectionalLight {
    visible: interior.interiorActive && !interior.isMirrorCopy
    eulerRotation: Qt.vector3d(interior.lightPitch, interior.lightYaw, 0)
    color: "#ffffff"
    brightness: 0.9
    castsShadow: false
  }

  // User file model: the holder hangs its Node subtree into the scene
  // through Object3D.parent. Loader.Ready can hand a transient null item
  // (guard); zero extents until bounds are valid keep the anchors
  // centered instead of guessing.
  Loader {
    id: modelLoader
    active: interior.modelActive
    source: "InteriorModel.qml"
    onLoaded: {
      item.sceneParent = Qt.binding(() => interior);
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
      item.mirrorCopy = Qt.binding(() => interior.isMirrorCopy);
      item.mirrorStrength = Qt.binding(() => interior.mirrorOpacity);
    }
  }
  readonly property var modelLoaderItem: modelLoader.status === Loader.Ready ? modelLoader.item : null

  // Presets: ONE unified Model for the six factory shapes.
  Node {
    id: shapePivot
    // View frame pose: the shape keeps the camera's orientation, so it
    // stands visually still while the cube turns behind it.
    rotation: interior.viewFrame ? interior.solid.interiorCameraRotation : Qt.quaternion(1, 0, 0, 0)
    visible: interior.presetActive
    // The spin lives in a SpinNode: an animated eulerRotation needs a node
    // without a rotation binding (a binding on the same node wins and the
    // spin never shows). The torus bookkeeping sits on THIS pivot because
    // the SpinNode only hosts content.
    property bool torus: interior.preset === Constants.InteriorObject.Torus
    // Loader.Ready survives a transient null item (guard).
    readonly property var torusGeometry: torusLoader.status === Loader.Ready && torusLoader.item !== null ? torusLoader.item.mesh : null
    property bool torusWarned: false
    // The torus mesh holder is an Item (Loaders only load Items) and only
    // contributes a Geometry object, so it lives OUTSIDE the SpinNode's
    // content list (list<Node>): QtQuick3D.Helpers' TorusGeometry behind
    // this Loader (isolation). Without Helpers the Loader warns once and
    // the torus falls back to #Cube: one honest shape, never an empty or
    // wrong node.
    Loader {
      id: torusLoader
      active: interior.preset === Constants.InteriorObject.Torus
      source: "InteriorTorus.qml"
      // radius/tubeRadius keep the authored 40/10 defaults (100-unit span).
      onStatusChanged: {
        // Distinguish a broken holder from missing Helpers (the slab pattern).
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
      // ONE preset model (unified): the five built-in meshes cover
      // cube/sphere/cylinder/cone/plane; the torus swaps the same model onto
      // the holder's TorusGeometry. The authored ring lies on XZ, so it
      // stands up with a 90 deg X rotation. pickable false: clicks stay with
      // the faces (ScreenView routes desktopAt/switchTo, never the
      // decoration).
      Model {
        source: shapePivot.torusGeometry === null ? (shapePivot.torus ? "#Cube" : ["", "#Cube", "#Sphere", "#Cylinder", "#Cone", "", "#Rectangle"][interior.preset]) : ""
        geometry: shapePivot.torusGeometry
        eulerRotation: shapePivot.torus ? Qt.vector3d(90, 0, 0) : Qt.vector3d(0, 0, 0)
        scale: shapePivot.torus ? Qt.vector3d(interior.unitScale, interior.unitScale, interior.unitScale) : Qt.vector3d(interior.unitScale * interior.presetGirth.x, interior.unitScale * interior.presetGirth.y, interior.unitScale * interior.presetGirth.z)
        // The #Cone built-in sits with its BASE at the origin (the others are
        // centered): shift it back so the anchors and the fit measure the
        // real volume, never a cone poking out through the ceiling.
        position: Qt.vector3d(0, -Constants.interiorPresetCenterY(interior.preset) * interior.unitScale, 0)
        pickable: false
        materials: interiorPresetMaterial
      }
    }
  }

  // Interior 2D image: an unlit Blend #Rectangle (alpha PNGs stay
  // see-through). Facing is absolute, not relative to the frame:
  // Billboard = normal to the camera; Rigid = the solid's own front
  // (+Z at azimuth 0).
  Node {
    id: imagePivot
    visible: interior.imageActive && interior.imageFitSize.width > 0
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

  // Aspect probe: decodes the SAME filtered source at 64 px wide (the
  // HullBackground probe pattern). imageFitSize reads only the w/h ratio, which
  // the scaled decode preserves; the visible map is the full-size Texture below.
  // Both decode ONLY while the Image source is active: an inactive
  // InteriorSource never loads the stored file.
  Image {
    id: imageReader
    source: interior.imageActive ? interior.imageSource : ""
    sourceSize.width: 64
    visible: false
  }

  Texture {
    id: imageTexture
    source: interior.imageActive ? interior.imageSource : ""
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
}
