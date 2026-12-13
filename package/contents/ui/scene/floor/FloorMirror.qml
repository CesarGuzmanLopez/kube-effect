/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// True mirror: the solid duplicated under a node scaled (1,-1,1) at
// 2*planeY. Each copy paints with its OWN Blend material over the SHARED
// captures (zero extra grabs); Blend + NoCulling handles the negative scale.
// Face and cap planes read the interior wall (wallHalfHeight) and the caps
// share the real mesh, so the reflection follows the solid exactly and never
// outgrows the plate Floor.qml draws under it.

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/geometry/hullGeometry.js" as Hull
import "../cube"
import "../../views/interior"

Node {
  id: mirror

  // The solid whose faces get mirrored (Cube: faceCount + faceNodeAt).
  required property Node facesSource
  // The real interior block: the copy reads its raw inputs and live spin
  // angle, so the reflection stays in phase (one clock, never two spins).
  required property Interior interiorSource
  // The real CapsPair: the copies share its capMesh and its resolved
  // per-side values. Caps ride the hull: no selector gates them.
  required property CapsPair capsSource

  // What reflects besides the hull (FloorReflectWindows/Interior,
  // resolved in ScreenView).
  property bool reflectWindows: true
  property bool reflectInterior: true

  // Floor gate (Floor.visible): the floor is on and has a non-zero strength.
  property bool mirrorOn: false
  // Per-screen gate (Cube.drawOnThisScreen): a hidden output builds no
  // mirror subtree, so the reflection pays nothing where nothing paints.
  property bool screenGate: true
  // Effective gate of every mirror child: both the floor and the screen.
  readonly property bool mirrorActive: mirrorOn && screenGate
  // Live camera yaw for the front-facing gate; ScreenView binds it only
  // while the mirror reflects.
  property real mirrorYaw: 0
  // Floor plane Y (Cube.Floor.planeY): the copy sits at 2*planeY, Y flipped.
  property real planeY: 0
  // Image strength (Floor.strength, from FloorIOR): the shared texture's
  // baseColor alpha; the floor above dims it further.
  property real strength: 0.5
  // Live when the floor shows and strength is non-zero (FloorIOR=1 means
  // no reflection: every copy hides, the mat itself still paints).
  readonly property bool reflecting: mirrorActive && strength > 0.001
  readonly property bool interiorOn: reflecting && reflectInterior

  visible: mirrorActive
  position: Qt.vector3d(0, 2 * planeY, 0)
  scale: Qt.vector3d(1, -1, 1)
  Repeater3D {
    // One delegate per face; model 0 while the floor or screen is off, so
    // no binding evaluates. facesSource is Node-typed (Cube at runtime).
    // qmllint disable missing-property unqualified
    model: mirror.mirrorActive ? mirror.facesSource.faceCount : 0
    delegate: Node {
      id: faceMirror
      required property int index
      // Live face node (null mid-sync hides the delegate). Reading faceCount
      // registers the dependency, so the bindings track resize/KCM without
      // recreating the delegates.
      readonly property var faceNode: mirror.facesSource.faceCount >= 0 ? mirror.facesSource.faceNodeAt(index) : null
      readonly property bool haveFace: faceNode !== null && faceNode !== undefined
      // Rear faces contribute no window quads to the mirror (their layers
      // would read as back caps at grazing angles).
      readonly property bool frontFacing: haveFace && Hull.frontFacing(faceNode.eulerRotation.y, mirror.mirrorYaw)
      visible: haveFace
      // Reproducing the face root's placement gives mesh and quads ONE
      // shared frame: the reflection stays exact under the negative scale.
      position: haveFace ? faceNode.position : Qt.vector3d(0, 0, 0)
      eulerRotation: haveFace ? faceNode.eulerRotation : Qt.vector3d(0, 0, 0)
      // (a) Hull face copy: mesh + SHARED grab Texture; the face Model's
      // own scale lives here, not on the root.
      Model {
        source: faceMirror.haveFace ? faceMirror.faceNode.mirrorModelSource : "#Rectangle"
        geometry: faceMirror.haveFace ? faceMirror.faceNode.mirrorModelGeometry : null
        scale: faceMirror.haveFace ? faceMirror.faceNode.mirrorModelScale : Qt.vector3d(1, 1, 1)
        pickable: false
        materials: mirrorMaterial
        PrincipledMaterial {
          id: mirrorMaterial
          baseColorMap: faceMirror.haveFace ? faceMirror.faceNode.mirrorTexture : null
          // Alpha rides the face's live opacity: the reflection fades with
          // the face while turning, never outlives it.
          baseColor: Qt.rgba(1, 1, 1, mirror.strength * (faceMirror.haveFace ? faceMirror.faceNode.faceOpacity : 1))
          lighting: PrincipledMaterial.NoLighting
          cullMode: Material.NoCulling
          // Same rule as the real face: at full strength the mirrored face
          // writes depth (Mask), so the reflected interior can never be
          // painted over it; only the fade uses Blend.
          alphaMode: mirror.strength * (faceMirror.haveFace ? faceMirror.faceNode.faceOpacity : 1) >= 0.99 ? PrincipledMaterial.Mask : PrincipledMaterial.Blend
          alphaCutoff: 0.5
        }
      }
      // (a2) Plate veil: the real face hides its grab holes behind a dark
      // rectangle at z=-2; reflecting it keeps the mirrored face clean.
      // Mirror-only Blend material: the shared one cannot fade per instance.
      Model {
        id: plateMirror
        visible: faceMirror.haveFace && mirror.reflecting && faceMirror.faceNode.windowLayers.plateNode.visible
        source: "#Rectangle"
        position: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.position : Qt.vector3d(0, 0, 0)
        scale: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.scale : Qt.vector3d(1, 1, 1)
        // The real plate's material, read for colour and live opacity (the
        // length guard covers the transient state before it exists).
        readonly property var srcMat: faceMirror.haveFace && faceMirror.faceNode.windowLayers.plateNode.materials.length > 0 ? faceMirror.faceNode.windowLayers.plateNode.materials[0] : null
        materials: plateMirrorMaterial
        pickable: false
        castsShadows: false
        receivesShadows: false
        PrincipledMaterial {
          id: plateMirrorMaterial
          lighting: PrincipledMaterial.NoLighting
          cullMode: Material.NoCulling
          alphaMode: PrincipledMaterial.Blend
          baseColor: plateMirror.srcMat !== null ? plateMirror.srcMat.baseColor : "#141719"
          opacity: mirror.strength * (plateMirror.srcMat !== null ? plateMirror.srcMat.opacity : 0)
        }
      }
      // (b) Window quads: mirror-only Blend over the SAME Textures (zero
      // grabs), alpha = layerOpacity x strength; the shared real material
      // cannot fade alone. NoCulling: the negative scale inverts winding.
      // Paint order under the flip: centroids sort back-to-front and the
      // (1,-1,1) scale mirrors the Y term. Harmless: the face texture is
      // holed exactly where its quads paint.
      // model 0 unless reflecting windows AND this face layers; the
      // negative scale flips the pile.
      Repeater3D {
        model: mirror.reflecting && mirror.reflectWindows && faceMirror.haveFace && faceMirror.frontFacing && faceMirror.faceNode.windowLayers.active ? faceMirror.faceNode.windowLayers.quadCount : 0
        delegate: Model {
          id: mirrorQuad
          required property int index
          // Reading revision + quadCount registers the dependency, so the
          // accessor re-resolves when the pile syncs or swaps a same-count row.
          readonly property var quadNode: faceMirror.haveFace && faceMirror.faceNode.windowLayers.revision >= 0 && faceMirror.faceNode.windowLayers.quadCount >= 0 ? faceMirror.faceNode.windowLayers.quadAt(index) : null
          readonly property bool haveQuad: quadNode !== null && quadNode !== undefined
          // The real quad's material is read for its Texture and live
          // opacity, never reused wholesale.
          readonly property var srcFront: haveQuad && quadNode.materials.length > 0 ? quadNode.materials[0] : null
          visible: haveQuad && quadNode.visible
          // Flat quads copy the #Rectangle; a bent layer copies its patch
          // (same ProceduralMesh) so the reflection follows the curve or the
          // fold instead of a plane.
          source: haveQuad ? quadNode.mirrorSource : "#Rectangle"
          geometry: haveQuad ? quadNode.mirrorGeometry : null
          position: haveQuad ? quadNode.position : Qt.vector3d(0, 0, 0)
          eulerRotation: haveQuad ? quadNode.eulerRotation : Qt.vector3d(0, 0, 0)
          scale: haveQuad ? quadNode.scale : Qt.vector3d(1, 1, 1)
          materials: [mirrorFrontMaterial]
          pickable: false
          castsShadows: false
          receivesShadows: false
          PrincipledMaterial {
            id: mirrorFrontMaterial
            lighting: PrincipledMaterial.NoLighting
            cullMode: Material.NoCulling
            alphaMode: PrincipledMaterial.Blend
            // One fade source: the real layer's live fade times the mirror
            // strength.
            baseColor: Qt.rgba(1, 1, 1, mirror.strength * (mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.opacity : 0))
            // The SAME Texture object: shared capture, shared crop transform.
            baseColorMap: mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.baseColorMap : null
          }
        }
      }
    }
    // qmllint enable missing-property
  }

  // Caps reflection: each side under the SAME flip, sharing the REAL active
  // mesh (flat lid, folded gear or the globe's spherical caps) and that
  // side's resolved values — the reflection copies the real silhouette and
  // deformed material, radius included. The bottom keeps the real z-180: the
  // parent's (1,-1,1) mirrors it again, so inverting here would undo the
  // reflection.
  // qmllint disable missing-property unqualified
  Repeater3D {
    model: mirror.reflecting && (mirror.capsSource.capTopVisible || mirror.capsSource.capBottomVisible) ? 2 : 0
    Cap {
      required property int index
      readonly property bool isTop: index === 0
      // Same per-side gate as CapsPair: each side draws only while its own
      // switch is on.
      visible: isTop ? capsSource.capTopVisible : capsSource.capBottomVisible
      mesh: capsSource.activeCapMesh
      // Spherical caps sit on the sphere (origin), flat caps on the +/-H/2
      // planes: the same cap plan the real pair uses.
      position: Qt.vector3d(0, (isTop ? 1 : -1) * mirror.capsSource.plan.y, 0)
      eulerRotation.z: isTop ? 0 : 180
      content: isTop ? capsSource.topContentType : capsSource.bottomContentType
      color1: isTop ? capsSource.capTopColor : capsSource.capBottomColor
      color2: isTop ? capsSource.capTopColor2 : capsSource.capBottomColor2
      gradientType: isTop ? capsSource.topGradientTypeResolved : capsSource.bottomGradientTypeResolved
      gradientStop: isTop ? capsSource.capTopGradientStop : capsSource.capBottomGradientStop
      imageSource: isTop ? capsSource.topImageSource : capsSource.bottomImageSource
      imageFit: isTop ? capsSource.topImageFitResolved : capsSource.bottomImageFitResolved
      // The cap's resolved opacity times the shared mirror strength.
      opacityValue: (isTop ? capsSource.topOpacityValue : capsSource.bottomOpacityValue) * mirror.strength
      // Deformed material: the sphere wraps the image/background with its
      // equirect UVs and the flat lids keep their planar UVs.
      spherical: capsSource.globeCaps
      north: isTop
      capHalf: capsSource.globeCaps ? capsSource.solid.globeCapHalf : 0
      backgroundMode: capsSource.solid.backgroundMode
      backgroundImageSource: capsSource.solid.backgroundImageSource
      backgroundEquirect: capsSource.solid.backgroundEquirect
      backgroundFit: capsSource.solid.backgroundImageFit
      backgroundColor1: capsSource.solid.backgroundColor
      backgroundColor2: capsSource.solid.backgroundColor2
      backgroundGradientType: capsSource.solid.backgroundGradientType
      backgroundGradientStop: capsSource.solid.backgroundGradientStop
      onImageUnavailable: reason => capsSource.reportCapImageFailure(isTop, reason)
    }
  }
  // qmllint enable missing-property

  // Interior reflection: a second Interior under the same flip, fed the raw
  // inputs and the live spin angle. It gates to an EXPLICIT Off source: a
  // null sourceRaw would resolve to the Model default and load behind it.
  Interior {
    id: interiorMirror
    solid: mirror.facesSource
    visible: mirror.interiorOn && interiorMirror.interiorActive
    sourceRaw: mirror.interiorOn ? mirror.interiorSource.sourceRaw : Constants.InteriorSource.Off
    modelFile: mirror.interiorOn ? mirror.interiorSource.modelFile : null
    modelExampleRaw: mirror.interiorOn ? mirror.interiorSource.modelExampleRaw : null
    modelScaleRaw: mirror.interiorSource.modelScaleRaw
    modelClipRaw: mirror.interiorSource.modelClipRaw
    image: mirror.interiorOn ? mirror.interiorSource.image : null
    objectRaw: mirror.interiorOn ? mirror.interiorSource.objectRaw : null
    frameRaw: mirror.interiorSource.frameRaw
    anchorXRaw: mirror.interiorSource.anchorXRaw
    anchorYRaw: mirror.interiorSource.anchorYRaw
    offsetXRaw: mirror.interiorSource.offsetXRaw
    offsetYRaw: mirror.interiorSource.offsetYRaw
    offsetXUnitsRaw: mirror.interiorSource.offsetXUnitsRaw
    offsetYUnitsRaw: mirror.interiorSource.offsetYUnitsRaw
    facingRaw: mirror.interiorSource.facingRaw
    sideRaw: mirror.interiorSource.sideRaw
    spin: false
    // Frozen clip pose: the copy follows transforms, never its own clock.
    modelPlayback: false
    spinCopyAngle: mirror.interiorOn ? mirror.interiorSource.spinAngle : -1
    // Swim leader: the copy's aquarium follows the original's transforms
    // (one Boids simulation, static holders, no second .glb read).
    atlantisSwimSource: mirror.interiorOn ? mirror.interiorSource.aquariumBlock : null
    // Hidden outputs run no swim clock in the copy either.
    screenVisible: mirror.interiorOn && mirror.facesSource.drawOnThisScreen   // qmllint disable missing-property
    // The copy runs its own bubbles/water clock (without the leader's gate
    // they stay frozen); far states stop it. One LOD step coarser than the
    // leader: faded under the floor, the halved cadence never shows.
    lodBias: 1
    sceneActive: mirror.interiorOn && mirror.interiorSource.sceneActive && interiorMirror.detailLevel < 2
    openSettled: mirror.interiorSource.openSettled
    viewRatio: mirror.interiorSource.viewRatio
    // The copy mirrors the leader's shake value: it never computes its own.
    disturbance: mirror.interiorSource.disturbance
    // Same fade as the hull and the quads: one strength, never a second
    // invented value.
    mirrorStrength: mirror.strength
    colorRaw: mirror.interiorSource.colorRaw
    lightYawRaw: mirror.interiorSource.lightYawRaw
    lightPitchRaw: mirror.interiorSource.lightPitchRaw
    // Quality is a leader decision: the copy never answers the schema default.
    lowQualityRaw: mirror.interiorSource.lowQualityRaw
    atlantisFishOnRaw: mirror.interiorSource.atlantisFishOnRaw
    atlantisFishCountRaw: mirror.interiorSource.atlantisFishCountRaw
    atlantisFishSizeRaw: mirror.interiorSource.atlantisFishSizeRaw
    atlantisFishSpeedRaw: mirror.interiorSource.atlantisFishSpeedRaw
    atlantisWaterOnRaw: mirror.interiorSource.atlantisWaterOnRaw
    atlantisWaterLevelRaw: mirror.interiorSource.atlantisWaterLevelRaw
    atlantisWaterOpacityRaw: mirror.interiorSource.atlantisWaterOpacityRaw
    atlantisWaveAmplitudeRaw: mirror.interiorSource.atlantisWaveAmplitudeRaw
    atlantisWaveSpeedRaw: mirror.interiorSource.atlantisWaveSpeedRaw
    atlantisWaterQualityRaw: mirror.interiorSource.atlantisWaterQualityRaw
    atlantisBreachOnRaw: mirror.interiorSource.atlantisBreachOnRaw
    atlantisBreachRateRaw: mirror.interiorSource.atlantisBreachRateRaw
    atlantisSeabedOnRaw: mirror.interiorSource.atlantisSeabedOnRaw
    atlantisBubblesOnRaw: mirror.interiorSource.atlantisBubblesOnRaw
    atlantisSeedRaw: mirror.interiorSource.atlantisSeedRaw
    // Christmas keys follow the leader's toggles, not the schema defaults.
    christmasTreesRaw: mirror.interiorSource.christmasTreesRaw
    christmasGiftsRaw: mirror.interiorSource.christmasGiftsRaw
    christmasSnowRaw: mirror.interiorSource.christmasSnowRaw
    christmasSnowmanRaw: mirror.interiorSource.christmasSnowmanRaw
    christmasSantaRaw: mirror.interiorSource.christmasSantaRaw
    christmasLightsRaw: mirror.interiorSource.christmasLightsRaw
    christmasGroundRaw: mirror.interiorSource.christmasGroundRaw
    christmasSeedRaw: mirror.interiorSource.christmasSeedRaw
    christmasLightModeRaw: mirror.interiorSource.christmasLightModeRaw
  }
}
