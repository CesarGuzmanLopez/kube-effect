/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Mirror: the solid duplicated under a node scaled (1,-1,1) at 2*planeY. Copies
// paint their own Blend over the shared captures and NoCulling absorbs the
// inverted winding; the caps share the real mesh, so nothing outgrows the plate.

import QtQuick
import QtQuick3D

import "../../domain/common/geometry/hullGeometry.js" as Hull
import "../cube"
import "../../views/interior"

Node {
  id: mirror

  // The solid whose faces get mirrored (Cube: faceCount + faceNodeAt).
  required property Node facesSource
  // The real interior block: the copy reads its raw inputs and live spin angle,
  // so the reflection stays in phase (one clock).
  required property Interior interiorSource
  // Solid geometry port shared with the leader Interior.
  required property VolumePort volume
  // The real CapsPair: the copies share its mesh and resolved per-side values.
  required property CapsPair capsSource

  // What reflects besides the hull (FloorReflectWindows/Interior).
  property bool reflectWindows: true
  property bool reflectInterior: true

  // Floor gate: Floor.visible (on, mesh ready, camera above the plane).
  property bool mirrorOn: false
  // Per-screen gate (Cube.drawOnThisScreen): a hidden output builds no mirror
  // subtree.
  property bool screenGate: true
  // Expo/Unfold/Fold/Burn hide the mirror along with the floor and caps.
  property bool expoHidden: false
  // Glide transition opacity for the whole solid (1 at rest, 0..1 fading).
  property real transitionOpacity: 1
  // ReflectHull: fake environment sheen (no RTT) on the mirrored hull from
  // the scene light probe; metalness/roughness derive from FloorIOR.
  property bool reflectHull: false
  property real reflectMetalness: 0
  property real reflectRoughness: 0.5
  // Every mirror child hangs off all gates.
  readonly property bool mirrorActive: mirrorOn && screenGate && !expoHidden && transitionOpacity > 0.001
  // Live camera yaw for the front-facing gate.
  property real mirrorYaw: 0
  // Floor plane Y: the node sits at 2*planeY with Y flipped.
  property real planeY: 0
  // Image strength (Floor.strength, from FloorIOR): baseColor alpha; the mat
  // above dims it further.
  property real strength: 0.5
  // Strength times the solid's transition opacity.
  readonly property real effectiveStrength: strength * Math.max(0, Math.min(1, transitionOpacity))
  // Floor shows and strength is non-zero (FloorIOR=1 hides every copy, the mat
  // still paints).
  readonly property bool reflecting: mirrorActive && effectiveStrength > 0.001
  readonly property bool interiorOn: reflecting && reflectInterior

  visible: mirrorActive
  position: Qt.vector3d(0, 2 * planeY, 0)
  scale: Qt.vector3d(1, -1, 1)
  Repeater3D {
    // One delegate per face; model 0 while the floor or screen is off, so no
    // binding evaluates (facesSource is Node-typed, a Cube at runtime).
    // qmllint disable missing-property unqualified
    model: mirror.mirrorActive ? mirror.facesSource.faceCount : 0
    delegate: Node {
      id: faceMirror
      required property int index
      // Live face node (null mid-sync hides the delegate); reading faceCount
      // keeps the bindings tracking without recreating delegates.
      readonly property var faceNode: mirror.facesSource.faceCount >= 0 ? mirror.facesSource.faceNodeAt(index) : null
      readonly property bool haveFace: faceNode !== null && faceNode !== undefined
      // Rear faces add no window quads (their layers would read as back caps at
      // grazing angles).
      readonly property bool frontFacing: haveFace && Hull.frontFacing(faceNode.eulerRotation.y, mirror.mirrorYaw)
      visible: haveFace
      // Copying the face placement gives mesh and quads one frame under the
      // negative scale.
      position: haveFace ? faceNode.position : Qt.vector3d(0, 0, 0)
      eulerRotation: haveFace ? faceNode.eulerRotation : Qt.vector3d(0, 0, 0)
      // Hull face copy: mesh + shared grab texture; the face scale lives here,
      // not on the root.
      Model {
        source: faceMirror.haveFace ? faceMirror.faceNode.mirrorModelSource : "#Rectangle"
        geometry: faceMirror.haveFace ? faceMirror.faceNode.mirrorModelGeometry : null
        scale: faceMirror.haveFace ? faceMirror.faceNode.mirrorModelScale : Qt.vector3d(1, 1, 1)
        pickable: false
        materials: mirrorMaterial
        PrincipledMaterial {
          id: mirrorMaterial
          baseColorMap: faceMirror.haveFace ? faceMirror.faceNode.mirrorTexture : null
          // Rides the face's live opacity, so the reflection fades with it.
          baseColor: Qt.rgba(1, 1, 1, mirror.strength * (faceMirror.haveFace ? faceMirror.faceNode.faceOpacity : 1))
          // ReflectHull on: fake environment sheen on the reflection copy
          // through the light probe (no RTT); off keeps NoLighting exactly.
          lighting: mirror.reflectHull ? PrincipledMaterial.FragmentLighting : PrincipledMaterial.NoLighting
          metalness: mirror.reflectHull ? mirror.reflectMetalness : 0
          roughness: mirror.reflectHull ? mirror.reflectRoughness : 0.5
          cullMode: Material.NoCulling
          // Same rule as the real face: full strength writes depth (Mask) so
          // the reflected interior cannot paint over it; only the fade uses
          // Blend.
          alphaMode: mirror.strength * (faceMirror.haveFace ? faceMirror.faceNode.faceOpacity : 1) >= 0.99 ? PrincipledMaterial.Mask : PrincipledMaterial.Blend
          alphaCutoff: 0.5
        }
      }
      // Plate veil: the real face hides its grab holes behind a dark rectangle
      // at z=-2 and the copy keeps the mirrored face clean. Own Blend material:
      // the shared one cannot fade per instance.
      Model {
        id: plateMirror
        visible: faceMirror.haveFace && mirror.reflecting && faceMirror.faceNode.windowLayers.plateNode.visible
        source: "#Rectangle"
        position: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.position : Qt.vector3d(0, 0, 0)
        scale: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.scale : Qt.vector3d(1, 1, 1)
        // Colour and live opacity exposed by the real plate (reading
        // QQuick3DModel::materials from a binding is not supported).
        readonly property color srcColor: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.plateColor : "#141719"
        readonly property real srcOpacity: faceMirror.haveFace ? faceMirror.faceNode.windowLayers.plateNode.plateOpacityValue : 0
        materials: plateMirrorMaterial
        pickable: false
        castsShadows: false
        receivesShadows: false
        PrincipledMaterial {
          id: plateMirrorMaterial
          lighting: PrincipledMaterial.NoLighting
          cullMode: Material.NoCulling
          alphaMode: PrincipledMaterial.Blend
          baseColor: plateMirror.srcColor
          opacity: mirror.strength * plateMirror.srcOpacity
        }
      }
      // Window quads: own Blend over the same textures, alpha = layerOpacity x
      // strength. NoCulling absorbs the inverted winding; the sort difference
      // under the flip is harmless because the face texture is holed where its
      // quads paint.
      Repeater3D {
        model: mirror.reflecting && mirror.reflectWindows && faceMirror.haveFace && faceMirror.frontFacing && faceMirror.faceNode.windowLayers.active ? faceMirror.faceNode.windowLayers.quadCount : 0
        delegate: Model {
          id: mirrorQuad
          required property int index
          // Revision + quadCount keep the accessor re-resolving when the pile
          // syncs.
          readonly property var quadNode: faceMirror.haveFace && faceMirror.faceNode.windowLayers.revision >= 0 && faceMirror.faceNode.windowLayers.quadCount >= 0 ? faceMirror.faceNode.windowLayers.quadAt(index) : null
          readonly property bool haveQuad: quadNode !== null && quadNode !== undefined
          // The real PrincipledMaterial, read for texture and live opacity.
          // WindowWobble swaps materials[0] to a CustomMaterial, so prefer the
          // quad's frontMat when present.
          readonly property var srcFront: haveQuad ? (quadNode.frontMat !== undefined && quadNode.frontMat !== null ? quadNode.frontMat : (quadNode.materials.length > 0 ? quadNode.materials[0] : null)) : null
          // One fade for the edge walls and the bent rim: the real layer
          // opacity times the mirror strength.
          readonly property real edgeAlpha: mirror.strength * (mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.opacity : 0)
          // Wall tint: the user's flat edge colour (its alpha replaced by the
          // mirror fade), else the 0.55 grey that separates the folded walls
          // from the covers.
          readonly property color edgeTint: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeColorOn ? Qt.rgba(mirrorQuad.quadNode.edgeColor.r, mirrorQuad.quadNode.edgeColor.g, mirrorQuad.quadNode.edgeColor.b, mirrorQuad.edgeAlpha) : Qt.rgba(0.55, 0.55, 0.55, mirrorQuad.edgeAlpha)
          // Bent rim tint: the real rim samples the capture untinted (white
          // baseColor), so the mirror must not grey it; the solid branch
          // still uses the user's edge colour with the mirror fade.
          readonly property color rimTint: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeColorOn ? mirrorQuad.edgeTint : Qt.rgba(1, 1, 1, mirrorQuad.edgeAlpha)
          visible: haveQuad && quadNode.visible
          // Flat quads copy the #Rectangle; a bent layer copies its patch, so
          // the reflection follows the curve or fold.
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
            // One fade source: the real fade times the mirror strength.
            baseColor: Qt.rgba(1, 1, 1, mirror.strength * (mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.opacity : 0))
            // Same texture object: shared capture and crop.
            baseColorMap: mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.baseColorMap : null
          }
          // Flat slab front cover: the root is the rear cover; this copy rides
          // the quad slab depth in front of it, over the mirror material. A
          // bent quad copies its patch-shaped cover below instead.
          Model {
            visible: mirrorQuad.haveQuad && mirrorQuad.quadNode.slabOn && !mirrorQuad.quadNode.bent
            source: "#Rectangle"
            position: Qt.vector3d(0, 0, mirrorQuad.haveQuad ? mirrorQuad.quadNode.slabThickness : 0)
            scale: Qt.vector3d(1, 1, 1)
            materials: [mirrorFrontMaterial]
            pickable: false
            castsShadows: false
            receivesShadows: false
          }

          // Bent slab front cover: the same shifted patch the real quad
          // paints, over the mirror material.
          Model {
            visible: mirrorQuad.haveQuad && mirrorQuad.quadNode.slabOn && mirrorQuad.quadNode.bent && mirrorQuad.quadNode.mirrorFrontGeometry !== null
            source: ""
            geometry: mirrorQuad.haveQuad ? mirrorQuad.quadNode.mirrorFrontGeometry : null
            materials: [mirrorFrontMaterial]
            pickable: false
            castsShadows: false
            receivesShadows: false
          }

          // Bent slab edge walls: the real rim mesh with the mirror edge tint
          // (flat colour or the shared capture), own Blend.
          Model {
            visible: mirrorQuad.haveQuad && mirrorQuad.quadNode.slabOn && mirrorQuad.quadNode.bent && mirrorQuad.quadNode.mirrorRimGeometry !== null
            source: ""
            geometry: mirrorQuad.haveQuad ? mirrorQuad.quadNode.mirrorRimGeometry : null
            materials: [mirrorRimMaterial]
            pickable: false
            castsShadows: false
            receivesShadows: false
            PrincipledMaterial {
              id: mirrorRimMaterial
              lighting: PrincipledMaterial.NoLighting
              cullMode: Material.NoCulling
              alphaMode: PrincipledMaterial.Blend
              // Same solid-edge switch as the real rim (WindowLayerEdgeSolid).
              depthDrawMode: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeDepthWrite ? Material.AlwaysDepthDraw : Material.OpaqueOnlyDepthDraw
              baseColor: mirrorQuad.rimTint
              // Solid edge: no capture at all (same rule as SlabWall).
              baseColorMap: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeColorOn ? null : (mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.baseColorMap : null)
            }
          }

          SlabWall {
            edge: "left"
            visible: mirrorQuad.haveQuad && mirrorQuad.quadNode.slabOn && !mirrorQuad.quadNode.bent
            solidColor: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeColorOn
            depthWrite: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeDepthWrite
            captureTexture: mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.baseColorMap : null
            faceWidth: mirrorQuad.haveQuad && mirrorQuad.quadNode.win !== null && mirrorQuad.quadNode.win.width > 0 ? mirrorQuad.quadNode.win.width : 0
            faceHeight: mirrorQuad.haveQuad && mirrorQuad.quadNode.win !== null && mirrorQuad.quadNode.win.height > 0 ? mirrorQuad.quadNode.win.height : 0
            thickness: mirrorQuad.haveQuad ? mirrorQuad.quadNode.slabThickness : 0
            materialColor: mirrorQuad.edgeTint
            materialAlphaMode: PrincipledMaterial.Blend
            wallPickable: false
          }

          SlabWall {
            edge: "right"
            visible: mirrorQuad.haveQuad && mirrorQuad.quadNode.slabOn && !mirrorQuad.quadNode.bent
            solidColor: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeColorOn
            depthWrite: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeDepthWrite
            captureTexture: mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.baseColorMap : null
            faceWidth: mirrorQuad.haveQuad && mirrorQuad.quadNode.win !== null && mirrorQuad.quadNode.win.width > 0 ? mirrorQuad.quadNode.win.width : 0
            faceHeight: mirrorQuad.haveQuad && mirrorQuad.quadNode.win !== null && mirrorQuad.quadNode.win.height > 0 ? mirrorQuad.quadNode.win.height : 0
            thickness: mirrorQuad.haveQuad ? mirrorQuad.quadNode.slabThickness : 0
            materialColor: mirrorQuad.edgeTint
            materialAlphaMode: PrincipledMaterial.Blend
            wallPickable: false
          }

          SlabWall {
            edge: "top"
            visible: mirrorQuad.haveQuad && mirrorQuad.quadNode.slabOn && !mirrorQuad.quadNode.bent
            solidColor: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeColorOn
            depthWrite: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeDepthWrite
            captureTexture: mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.baseColorMap : null
            faceWidth: mirrorQuad.haveQuad && mirrorQuad.quadNode.win !== null && mirrorQuad.quadNode.win.width > 0 ? mirrorQuad.quadNode.win.width : 0
            faceHeight: mirrorQuad.haveQuad && mirrorQuad.quadNode.win !== null && mirrorQuad.quadNode.win.height > 0 ? mirrorQuad.quadNode.win.height : 0
            thickness: mirrorQuad.haveQuad ? mirrorQuad.quadNode.slabThickness : 0
            materialColor: mirrorQuad.edgeTint
            materialAlphaMode: PrincipledMaterial.Blend
            wallPickable: false
          }

          SlabWall {
            edge: "bottom"
            visible: mirrorQuad.haveQuad && mirrorQuad.quadNode.slabOn && !mirrorQuad.quadNode.bent
            solidColor: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeColorOn
            depthWrite: mirrorQuad.haveQuad && mirrorQuad.quadNode.edgeDepthWrite
            captureTexture: mirrorQuad.srcFront !== null ? mirrorQuad.srcFront.baseColorMap : null
            faceWidth: mirrorQuad.haveQuad && mirrorQuad.quadNode.win !== null && mirrorQuad.quadNode.win.width > 0 ? mirrorQuad.quadNode.win.width : 0
            faceHeight: mirrorQuad.haveQuad && mirrorQuad.quadNode.win !== null && mirrorQuad.quadNode.win.height > 0 ? mirrorQuad.quadNode.win.height : 0
            thickness: mirrorQuad.haveQuad ? mirrorQuad.quadNode.slabThickness : 0
            materialColor: mirrorQuad.edgeTint
            materialAlphaMode: PrincipledMaterial.Blend
            wallPickable: false
          }
        }
      }
    }
    // qmllint enable missing-property
  }

  // Caps: each side under the same flip, sharing the real active mesh and its
  // resolved values. The bottom keeps the real z-180: the parent's (1,-1,1)
  // mirrors it again, so inverting here would undo the reflection.
  // qmllint disable missing-property unqualified
  Repeater3D {
    model: mirror.reflecting && (mirror.capsSource.capTopVisible || mirror.capsSource.capBottomVisible) ? 2 : 0
    Cap {
      required property int index
      readonly property bool isTop: index === 0
      // Same per-side gate as CapsPair.
      visible: isTop ? capsSource.capTopVisible : capsSource.capBottomVisible
      mesh: capsSource.activeCapMesh
      // Spherical caps sit on the sphere, flat caps on the ±H/2 planes: the same
      // cap plan as the real pair.
      position: Qt.vector3d(0, (isTop ? 1 : -1) * mirror.capsSource.plan.y, 0)
      eulerRotation.z: isTop ? 0 : 180
      content: isTop ? capsSource.topContentType : capsSource.bottomContentType
      color1: isTop ? capsSource.capTopColor : capsSource.capBottomColor
      color2: isTop ? capsSource.capTopColor2 : capsSource.capBottomColor2
      gradientType: isTop ? capsSource.topGradientTypeResolved : capsSource.bottomGradientTypeResolved
      gradientStop: isTop ? capsSource.capTopGradientStop : capsSource.capBottomGradientStop
      imageSource: isTop ? capsSource.topImageSource : capsSource.bottomImageSource
      imageFit: isTop ? capsSource.topImageFitResolved : capsSource.bottomImageFitResolved
      // Resolved cap opacity x the mirror strength.
      opacityValue: (isTop ? capsSource.topOpacityValue : capsSource.bottomOpacityValue) * mirror.effectiveStrength
      // Deformed material: equirect UVs on the sphere, planar on the flat lids.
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
      reflectHull: mirror.reflectHull
      onImageUnavailable: reason => capsSource.reportCapImageFailure(isTop, reason)
    }
  }
  // qmllint enable missing-property

  // Interior copy under the same flip, fed the raw inputs and the live spin
  // angle. Explicit Off source while off: a null sourceRaw would resolve to the
  // Model default and load behind it.
  FloorMirrorInterior {
    interiorSource: mirror.interiorSource
    volume: mirror.volume
    mirrorOn: mirror.interiorOn
    screenOn: mirror.facesSource !== null && mirror.facesSource !== undefined ? mirror.facesSource.drawOnThisScreen === true : false // qmllint disable missing-property
    mirrorFade: mirror.effectiveStrength
  }
}
