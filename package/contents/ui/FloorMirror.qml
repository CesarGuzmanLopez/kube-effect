/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// True mirror of the solid under a node scaled (1, -1, 1) at 2*planeY. The
// hull always reflects (each face's mesh + SHARED grab Texture, read live via
// Cube.faceNodeAt); window-layer quads and the interior reflect too when
// FloorReflectWindows / FloorReflectInterior are on. Window quads reuse the
// real LayerQuad materials (zero extra captures); the interior is a second
// copy fed the original's live spin. The water volume reflects whenever it is
// active, sharing the SAME mesh and material (zero extra rebuild/capture), so
// fill and slosh stay in phase; the inlet tap and overflow jets reflect too,
// sharing their meshes/material. Blend + NoCulling handles the flip.

import QtQuick
import QtQuick3D

Node {
  id: mirror

  // The solid whose faces get mirrored (Cube: faceCount + faceNodeAt).
  required property Node facesSource
  // The real interior block: the mirror copy reads its RAW inputs and its
  // live spin angle, so the reflection stays in phase (one clock, never two
  // drifting spins) and loads nothing while the floor is off.
  required property Interior interiorSource
  // The real water block: the mirror shares its LIVE mesh and material (one
  // geometry, zero extra rebuild/capture), so fill and slosh reflect in phase.
  required property Water waterSource

  // What the mirror reflects besides the hull (the hull always reflects):
  // FloorReflectWindows / FloorReflectInterior, resolved in ScreenView.
  property bool reflectWindows: true
  property bool reflectInterior: true

  property bool mirrorOn: false
  // The floor plane's Y (Cube.Floor.planeY): the mirror is the reflection
  // about THIS plane, so the copy sits at 2*planeY with Y flipped.
  property real planeY: 0
  // Image strength (Floor.strength, from FloorIOR): blended into the shared
  // grab texture's baseColor alpha; the floor above dims it further.
  property real strength: 0.5
  // Reflection live: the floor shows AND strength is non-zero (FloorIOR = 1
  // -> strength 0 -> "sin reflejo": quads/plate/interior hide; the hull copy
  // already fades to alpha 0). The mat itself still paints.
  readonly property bool reflecting: mirrorOn && strength > 0.001
  readonly property bool interiorOn: reflecting && reflectInterior

  visible: mirrorOn
  position: Qt.vector3d(0, 2 * planeY, 0)
  scale: Qt.vector3d(1, -1, 1)
  Repeater3D {
    // One delegate per face; created/destroyed only when the count changes.
    // model 0 while the floor is off: zero nodes (the parity contract), and no
    // delegate binding evaluates. facesSource is Node-typed (Cube at runtime).
    // qmllint disable missing-property
    model: mirror.mirrorOn ? mirror.facesSource.faceCount : 0
    delegate: Node {
      id: faceMirror
      required property int index
      // Live face node (null mid-sync -> invisible delegate). Reading faceCount
      // registers the dependency so the accessor re-resolves when faces sync;
      // per-property bindings below then track resize/KCM without recreation.
      readonly property var faceNode: mirror.facesSource.faceCount >= 0 ? mirror.facesSource.faceNodeAt(index) : null
      readonly property bool haveFace: faceNode !== null && faceNode !== undefined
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
          baseColor: Qt.rgba(1, 1, 1, mirror.strength)
          lighting: PrincipledMaterial.NoLighting
          cullMode: Material.NoCulling
          alphaMode: PrincipledMaterial.Blend
        }
      }
      // (a2) Plate veil: the real face hides its grab holes behind a dark
      // #Rectangle at z=-2; reflecting it (SHARED Blend/NoCulling material,
      // flip-safe) keeps the mirrored face clean even with windows off.
      Model {
        visible: faceMirror.haveFace && mirror.reflecting && faceMirror.faceNode.windowLayers.plateNode.visible
        source: "#Rectangle"
        position: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.position : Qt.vector3d(0, 0, 0)
        scale: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.scale : Qt.vector3d(1, 1, 1)
        materials: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.materials : []
        pickable: false
        castsShadows: false
        receivesShadows: false
      }
      // (b) Window-layer quads: each copies the real LayerQuad's SHARED
      // materials (same textures -> zero extra grabs) and local transform.
      // model 0 unless reflecting windows AND this face layers (LOD already
      // zeroes inactive faces); the mirror's negative scale flips the pile.
      // Flat quads (NoCulling) flip cleanly; slab boxes share BackFaceCulling,
      // which the negative scale inverts (known shared-material limitation).
      Repeater3D {
        model: mirror.reflecting && mirror.reflectWindows && faceMirror.haveFace && faceMirror.faceNode.windowLayers.active ? faceMirror.faceNode.windowLayers.quadCount : 0
        delegate: Model {
          required property int index
          // Reading revision + quadCount registers the dependency so the
          // accessor re-resolves when the pile syncs or swaps a same-count
          // row (the faceNode pattern).
          readonly property var quadNode: faceMirror.haveFace && faceMirror.faceNode.windowLayers.revision >= 0 && faceMirror.faceNode.windowLayers.quadCount >= 0 ? faceMirror.faceNode.windowLayers.quadAt(index) : null
          readonly property bool haveQuad: quadNode !== null && quadNode !== undefined
          visible: haveQuad && quadNode.visible
          source: haveQuad ? quadNode.source : "#Rectangle"
          geometry: haveQuad ? quadNode.geometry : null
          position: haveQuad ? quadNode.position : Qt.vector3d(0, 0, 0)
          eulerRotation: haveQuad ? quadNode.eulerRotation : Qt.vector3d(0, 0, 0)
          scale: haveQuad ? quadNode.scale : Qt.vector3d(1, 1, 1)
          materials: haveQuad ? quadNode.materials : []
          pickable: false
          castsShadows: false
          receivesShadows: false
        }
      }
    }
    // qmllint enable missing-property
  }

  // Interior reflection: a SECOND Interior under the same flip, fed the real
  // block's RAW inputs and its live spin angle (one clock, exact phase). The
  // copy inherits scale (1,-1,1), turns upside-down about the plane and emits
  // no light of its own. Gated off (source Off, inputs cleared) unless the
  // floor reflects AND interior reflection is on: it paints and loads nothing
  // then (virgin-cube parity). A 3D model loads twice while the floor shows.
  Interior {
    id: interiorMirror
    solid: mirror.facesSource
    visible: mirror.interiorOn && interiorMirror.interiorActive
    sourceRaw: mirror.interiorOn ? mirror.interiorSource.sourceRaw : null
    modelFile: mirror.interiorOn ? mirror.interiorSource.modelFile : null
    modelScaleRaw: mirror.interiorSource.modelScaleRaw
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
    colorRaw: mirror.interiorSource.colorRaw
    lightYawRaw: mirror.interiorSource.lightYawRaw
    lightPitchRaw: mirror.interiorSource.lightPitchRaw
  }

  // Water reflection: ONE Model sharing the real water's mesh and material
  // (zero extra rebuild/capture). The mirror node's scale (1,-1,1) at 2*planeY
  // flips it exactly; the geometry already holds cube-local coordinates, so the
  // local pose is identity. model 0 unless the floor reflects AND the water is
  // active AND its mesh is ready: Floor off (or Water off, or sheet mode) costs
  // zero water-mirror nodes (virgin-cube parity). No extra toggle: water is
  // solid content and reflects with the hull.
  Repeater3D {
    model: mirror.reflecting && mirror.waterSource.waterActive && mirror.waterSource.mesh !== null ? 1 : 0
    delegate: Model {
      source: ""
      geometry: mirror.waterSource.mesh
      materials: mirror.waterSource.waterMaterial
      pickable: false
      castsShadows: false
      receivesShadows: false
    }
  }

  // Tap + overflow jet reflections: share the real jets' meshes and material
  // (zero extra rebuild/capture), gated exactly like the real jets so Floor off
  // / Water off / tap off / no gaps cost zero mirror nodes.
  Repeater3D {
    model: mirror.reflecting && mirror.waterSource.tapActive && mirror.waterSource.tapMesh !== null ? 1 : 0
    delegate: Model {
      source: ""
      geometry: mirror.waterSource.tapMesh
      materials: mirror.waterSource.jetMaterial
      pickable: false
      castsShadows: false
      receivesShadows: false
    }
  }
  Repeater3D {
    model: mirror.reflecting && mirror.waterSource.overflowActive && mirror.waterSource.overflowMesh !== null ? 1 : 0
    delegate: Model {
      source: ""
      geometry: mirror.waterSource.overflowMesh
      materials: mirror.waterSource.jetMaterial
      pickable: false
      castsShadows: false
      receivesShadows: false
    }
  }
}
