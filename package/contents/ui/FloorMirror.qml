/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// True mirror of the solid under a node scaled (1, -1, 1) at 2*planeY. The
// hull and the caps always reflect (each face's mesh + SHARED grab Texture,
// read live via Cube.faceNodeAt; the caps share CapsPair.capMesh); window-
// layer quads and the interior reflect too when FloorReflectWindows /
// FloorReflectInterior are on. Every copy paints with its OWN Blend material
// over the real SHARED captures (zero extra grabs): the direct-view
// materials are Mask/opacity-1 by design and a shared object cannot carry
// the per-instance strength fade a reflection needs. The interior is a
// second copy fed the original's live spin. Blend + NoCulling handles the
// flip.

import QtQuick
import QtQuick3D

import "constants.js" as Constants
import "atlantisGeometry.js" as Geometry

Node {
  id: mirror

  // The solid whose faces get mirrored (Cube: faceCount + faceNodeAt).
  required property Node facesSource
  // The real interior block: the mirror copy reads its RAW inputs and its
  // live spin angle, so the reflection stays in phase (one clock, never two
  // drifting spins) and loads nothing while the floor is off.
  required property Interior interiorSource
  // The real CapsPair: the copies share its capMesh and read its resolved
  // per-side values (the interiorSource pattern: raw wiring upstream, this
  // node only reflects). Caps ride the hull: no selector gates them.
  required property CapsPair capsSource

  // What the mirror reflects besides the hull (the hull always reflects):
  // FloorReflectWindows / FloorReflectInterior, resolved in ScreenView.
  property bool reflectWindows: true
  property bool reflectInterior: true

  // Floor gate (Floor.visible): the floor is on and has a non-zero strength.
  property bool mirrorOn: false
  // Per-screen gate (Cube.drawOnThisScreen / ScreenView): a hidden output
  // builds NO mirror subtree (faces, caps, window quads, interior copy), so
  // the reflection never pays geometry or loaders on a screen that does not
  // paint.
  property bool screenGate: true
  // Effective gate of every mirror child: both the floor and the screen.
  readonly property bool mirrorActive: mirrorOn && screenGate
  // Live camera yaw for the reflection front-facing gate (ScreenView binds
  // it only while the mirror reflects: no decomposition otherwise).
  property real mirrorYaw: 0
  // The floor plane's Y (Cube.Floor.planeY): the mirror is the reflection
  // about THIS plane, so the copy sits at 2*planeY with Y flipped.
  property real planeY: 0
  // Image strength (Floor.strength, from FloorIOR): blended into the shared
  // grab texture's baseColor alpha; the floor above dims it further.
  property real strength: 0.5
  // Reflection live: the floor shows AND strength is non-zero (FloorIOR = 1
  // -> strength 0 -> "sin reflejo": quads/plate/interior hide; the hull copy
  // already fades to alpha 0). The mat itself still paints.
  readonly property bool reflecting: mirrorActive && strength > 0.001
  readonly property bool interiorOn: reflecting && reflectInterior

  visible: mirrorActive
  position: Qt.vector3d(0, 2 * planeY, 0)
  scale: Qt.vector3d(1, -1, 1)
  Repeater3D {
    // One delegate per face; created/destroyed only when the count changes.
    // model 0 while the floor or the screen is off: zero nodes (the parity
    // contract), and no delegate binding evaluates. facesSource is Node-typed
    // (Cube at runtime).
    // qmllint disable missing-property unqualified
    model: mirror.mirrorActive ? mirror.facesSource.faceCount : 0
    delegate: Node {
      id: faceMirror
      required property int index
      // Live face node (null mid-sync -> invisible delegate). Reading faceCount
      // registers the dependency so the accessor re-resolves when faces sync;
      // per-property bindings below then track resize/KCM without recreation.
      readonly property var faceNode: mirror.facesSource.faceCount >= 0 ? mirror.facesSource.faceNodeAt(index) : null
      readonly property bool haveFace: faceNode !== null && faceNode !== undefined
      // Reflection LOD: rear faces contribute no window quads to the mirror
      // (their layers would read as back caps at grazing angles). The real
      // cube keeps its NoCulling / always-paint contract untouched.
      readonly property bool frontFacing: haveFace && Geometry.frontFacing(faceNode.eulerRotation.y, mirror.mirrorYaw)
      visible: haveFace
      // The face ROOT carries only placement; reproducing it here gives the
      // face mesh and the window quads below ONE shared frame (each quad's
      // local transform is relative to this same root, so the reflection is
      // geometrically exact under the mirror's negative scale).
      position: haveFace ? faceNode.position : Qt.vector3d(0, 0, 0)
      eulerRotation: haveFace ? faceNode.eulerRotation : Qt.vector3d(0, 0, 0)
      // (a) Hull face copy: mesh + the SHARED grab Texture (one capture, two
      // consumers). The face Model's own scale lives here, not on the root.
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
          // the face while turning (FaceRotationOpacity), never outlives it.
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
      // #Rectangle at z=-2; reflecting it keeps the mirrored face clean even
      // with windows off. Mirror-only Blend material (the shared plate object
      // cannot fade per instance): alpha = the live plate opacity times
      // mirror.strength, so the veil dims with the rest of the reflection.
      Model {
        id: plateMirror
        visible: faceMirror.haveFace && mirror.reflecting && faceMirror.faceNode.windowLayers.plateNode.visible
        source: "#Rectangle"
        position: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.position : Qt.vector3d(0, 0, 0)
        scale: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.scale : Qt.vector3d(1, 1, 1)
        // The real plate's material, READ for colour and live opacity (the
        // length guard covers the transient delegate-before-material state).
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
      // (b) Window-layer quads: each copy reads the real LayerQuad's live
      // local transform but paints with a MIRROR-ONLY material: the real
      // object is Mask with opacity = layerOpacity (hard 1 at rest) by
      // direct-view contract, so a reflected window shared fully opaque tiles
      // with no strength fade (shared by identity: dimming it would erase
      // the real window too). The mirror materials reference the SAME Texture
      // objects (one capture, two consumers, zero extra grabs) as Blend with
      // alpha = layerOpacity x strength: the reflection fades as one image
      // and keeps the window's own transparency. NoCulling: the negative
      // parent scale inverts winding, so a culled skin would drop the
      // mirrored front face.
      // Paint order under the flip: copies sort back-to-front by node
      // centroid, and a high quad's centroid can read farther than its own
      // face copy (the (1,-1,1) scale mirrors the Y term) — harmless: the
      // face texture is holed exactly where its quads paint.
      // model 0 unless reflecting windows AND this face layers (LOD already
      // zeroes inactive faces); the mirror's negative scale flips the pile.
      Repeater3D {
        model: mirror.reflecting && mirror.reflectWindows && faceMirror.haveFace && faceMirror.frontFacing && faceMirror.faceNode.windowLayers.active ? faceMirror.faceNode.windowLayers.quadCount : 0
        delegate: Model {
          id: mirrorQuad
          required property int index
          // Reading revision + quadCount registers the dependency so the
          // accessor re-resolves when the pile syncs or swaps a same-count
          // row (the faceNode pattern).
          readonly property var quadNode: faceMirror.haveFace && faceMirror.faceNode.windowLayers.revision >= 0 && faceMirror.faceNode.windowLayers.quadCount >= 0 ? faceMirror.faceNode.windowLayers.quadAt(index) : null
          readonly property bool haveQuad: quadNode !== null && quadNode !== undefined
          // The real quad's ONE material READ for its Texture and live
          // opacity, never reused wholesale.
          readonly property var srcFront: haveQuad && quadNode.materials.length > 0 ? quadNode.materials[0] : null
          visible: haveQuad && quadNode.visible
          source: "#Rectangle"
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
            // Alpha rides the real layer's live fade times the mirror's
            // strength: one fade source, never a second invented value.
            baseColor: Qt.rgba(1, 1, 1, mirror.strength * (mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.opacity : 0))
            // The SAME Texture object: shared capture, shared crop transform.
            baseColorMap: mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.baseColorMap : null
          }
        }
      }
    }
    // qmllint enable missing-property
  }

  // Caps reflection: both closing caps under the SAME flip. The copies share
  // CapsPair.capMesh (one ProceduralMesh, not a rebuild) and read the pair's
  // RESOLVED per-side values, replicating the real delegate's bindings; the
  // bottom keeps the real z-180 (the parent's (1,-1,1) mirrors it again —
  // inverting here would undo the reflection). Each copy grabs its own 512 px
  // STATIC surface item: cap content is not a window capture, in line with
  // the zero-extra-grabs contract. Image/surface failures flow into the
  // pair's per-side budget, so real and reflected cap share ONE console.warn
  // per side, never two. Model 0 unless the mirror is live (virgin-cube
  // parity: no copies and no grabs while Floor is off or strength is 0).
  // qmllint disable missing-property unqualified
  Repeater3D {
    model: mirror.reflecting && mirror.capsSource.capsActive ? 2 : 0
    Cap {
      required property int index
      readonly property bool isTop: index === 0
      visible: (isTop ? capsSource.capTop : capsSource.capBottom) && capsSource.capsActive && capsSource.capMesh !== null
      mesh: capsSource.capMesh
      position: Qt.vector3d(0, (isTop ? 1 : -1) * mirror.facesSource.faceSize.height / 2, 0)
      eulerRotation.z: isTop ? 0 : 180
      content: isTop ? capsSource.topContentType : capsSource.bottomContentType
      color1: isTop ? capsSource.capTopColor : capsSource.capBottomColor
      color2: isTop ? capsSource.capTopColor2 : capsSource.capBottomColor2
      gradientType: isTop ? capsSource.topGradientTypeResolved : capsSource.bottomGradientTypeResolved
      gradientStop: isTop ? capsSource.capTopGradientStop : capsSource.capBottomGradientStop
      imageSource: isTop ? capsSource.topImageSource : capsSource.bottomImageSource
      imageFit: isTop ? capsSource.topImageFitResolved : capsSource.bottomImageFitResolved
      // The cap's own resolved opacity times the SAME strength that fades the
      // hull and the quads: one fade, never a second invented value.
      opacityValue: (isTop ? capsSource.topOpacityValue : capsSource.bottomOpacityValue) * mirror.strength
      onImageUnavailable: reason => capsSource.reportCapImageFailure(isTop, reason)
    }
  }
  // qmllint enable missing-property

  // Interior reflection: a SECOND Interior under the same flip, fed the real
  // block's RAW inputs and its live spin angle (one clock, exact phase). The
  // copy inherits scale (1,-1,1), turns upside-down about the plane and emits
  // no light of its own. Gated off (EXPLICIT source Off, inputs cleared)
  // unless the floor reflects AND interior reflection is on: it paints and
  // loads nothing then (virgin-cube parity); a null sourceRaw would resolve
  // to the Model default and load the example behind the closed gate. A 3D
  // model loads twice while the floor shows;
  // an animated .glb pays a second file read and runs its OWN playback Timer
  // (the copy's clip clock starts at its own load, so the reflection can
  // trail the original by the load delta; only the spin is phase-locked
  // through spinCopyAngle). The Atlantis school is cheaper: the copy's
  // Aquarium FOLLOWS the original's live transforms (one Boids simulation)
  // and its fish holders keep the static pose (no second read, no Timer).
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
    spinCopyAngle: mirror.interiorOn ? mirror.interiorSource.spinAngle : -1
    // Swim leader: the copy's aquarium binds the original's fish transforms.
    atlantisSwimSource: mirror.interiorOn ? mirror.interiorSource.aquariumBlock : null
    // Hidden outputs run no swim clock in the copy either.
    screenVisible: mirror.interiorOn && mirror.facesSource.drawOnThisScreen   // qmllint disable missing-property
    // The copy runs its own bubbles/water clock: without the leader's gate its
    // pool and sheets stay frozen (and it still paid their loaders).
    // Far states stop the COPY's clock: its water/bubbles simulation is pure
    // duplication and at that distance it reads as a frozen sheet either way.
    // The reflection runs one LOD step coarser than the leader: the copy is
    // faded and under the floor, so the halved cadence never shows, while the
    // tank you look at keeps its full rate.
    lodBias: 1
    sceneActive: mirror.interiorOn && mirror.interiorSource.sceneActive && interiorMirror.detailLevel < 2
    openSettled: mirror.interiorSource.openSettled
    viewRatio: mirror.interiorSource.viewRatio
    // The copy mirrors the leader's shake value: it never computes its own.
    disturbance: mirror.interiorSource.disturbance
    // The interior copy fades with the SAME strength as the hull/window
    // reflection (mirror.strength, from FloorIOR): one fade, never a second
    // invented value.
    mirrorStrength: mirror.strength
    colorRaw: mirror.interiorSource.colorRaw
    lightYawRaw: mirror.interiorSource.lightYawRaw
    lightPitchRaw: mirror.interiorSource.lightPitchRaw
    // Quality is a leader decision: without this the copy answered the schema
    // default (low quality) and painted sprite fish inside a high-quality tank.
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
    // Christmas keys: the mirror paints its own copy, so it must follow the
    // leader's toggles instead of answering the schema defaults.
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
