/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D
import QtQuick3D.Helpers

import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry

// One edge wall of a window-layer slab (LayerQuad, mirrored by
// FloorMirror): a quad folded 1:1 along the matching quad border, in
// quad-local units (the parent quad scale carries the window size).
// The rectangle spans the slab depth (thickness) and the full opposite
// edge; its centre sits at thickness/2, so the front edge
// (z = thickness) shows the texture border line and the wall samples the
// thickness-px stripe next to that border, reflected backwards to z = 0.
//
// One capture per layer: the wall geometry carries per-edge UVs (computed by
// layerGeometry.slabWallGeometry in window-relative 0..1), so the material
// reuses the front cover's cropped Texture object instead of building its own
// Texture from the capture item. The shared Texture's crop transform composes
// with those UVs, so a calibrated bbox crop stays aligned on the walls too.
//
// Orientation (derived, not guessed; see slabWallGeometry): the quad's
// local -Z is the outward normal after the edge rotation, and the triangle
// winding is CCW seen from -Z, so the normals and winding face OUTWARD:
//   left    rotY +90: local +X -> -Z, so UV u=0 is the front border
//           (samples u 0..t/W going back).
//   right   rotY -90: local +X -> +Z, so UV u=1 is the front border
//           (samples u 1-t/W..1 going back).
//   top     rotX +90: local +Y -> +Z, so UV v=1 is the front border
//           (samples v 1-t/H..1 going back).
//   bottom  rotX -90: local +Y -> -Z, so UV v=0 is the front border
//           (samples v 0..t/H going back).
// Callers keep NoCulling (the floor mirror's inverted scale flips the winding)
// and NoLighting (unlit shading).
// The materialColor tint is the edge shading that separates the folded wall
// from the flat covers (grey multiplier: #8c8c8c on the real walls, 0.55
// luminance on the mirror); front and rear covers carry no tint. solidColor
// drops the capture and paints materialColor flat instead
// (WindowLayerEdgeColorOn): no stripe is sampled, no folded border shows.
//
// Alpha rule: the edge is ALWAYS Blend, never Mask. The folded stripe (and
// the bent rim) samples the t-px border of the capture, where window
// margins, rounded corners and the background are transparent; a Mask
// cutoff would punch holes in the edge or drop it altogether. Blend keeps
// the stripe whole and the edge inherits the window opacity (1 at rest,
// WindowLayerRotationOpacity while rotating), so it fades exactly like the
// window. Front and rear covers keep their own Mask/Blend with alphaCutoff;
// materialAlphaCutoff is inert here because no caller passes Mask.
//
// Depth rule (WindowLayerEdgeSolid, factory on): a blended wall writes no
// depth by itself, so the background and the far side of the slab showed
// through and the layer read as a hollow box. depthWrite makes the wall
// write depth (Material.AlwaysDepthDraw) and it reads as a solid block; off
// only stops that depth write, so the edge still blends over what is behind
// it (it does NOT become fully translucent). With the write on, an alpha-0
// fragment still writes depth, so it can occlude content behind during the
// rotation. Caveat: depth on a blended surface can reorder quads stacked very
// close and can hide floor-mirror content, which is why it is a switch and
// not unconditional.
Model {
  id: wall

  // Pick identity, read by ScreenView on a hit (null on the mirror).
  property QtObject desktop: null
  // KWin Window of the layered hit (WindowDragMove), null on the mirror.
  property QtObject window: null
  // The front cover's Texture object (already cropped), shared by every wall
  // so the layer keeps ONE capture.
  property var captureTexture: null
  // Window size and slab depth in px (thickness is the resolved value).
  property real faceWidth: 0
  property real faceHeight: 0
  property real thickness: 0
  // "left" | "right" | "top" | "bottom".
  property string edge: "left"
  // Material style: opacity multiplies the sampled alpha; the color is
  // the wall tint (grey edge shading; white only as the default). On the
  // mirror copies its alpha carries the mirror strength. solidColor drops
  // the capture entirely and paints this colour flat
  // (WindowLayerEdgeColorOn): no folded stripe, one unlit tint.
  property bool solidColor: false
  property real materialOpacity: 1
  property color materialColor: "#ffffff"
  // Blend by default and never Mask: see the alpha rule above. alphaCutoff
  // only bites under Mask, which the edge does not use.
  property int materialAlphaMode: PrincipledMaterial.Blend
  property real materialAlphaCutoff: 0.5
  // Solid edge: the wall writes depth so it hides what is behind it (see the
  // depth rule above).
  property bool depthWrite: true
  property int materialCullMode: Material.NoCulling
  // Real walls pick their desktop; the mirror never selects.
  property bool wallPickable: false

  readonly property var wallGeometry: LayerGeometry.slabWallGeometry(wall.edge, wall.thickness, wall.faceWidth, wall.faceHeight)

  source: ""
  pickable: wall.wallPickable
  castsShadows: false
  receivesShadows: false
  position: wall.edge === "left" ? Qt.vector3d(-50, 0, wall.thickness / 2) : wall.edge === "right" ? Qt.vector3d(50, 0, wall.thickness / 2) : wall.edge === "top" ? Qt.vector3d(0, 50, wall.thickness / 2) : Qt.vector3d(0, -50, wall.thickness / 2)
  eulerRotation: wall.edge === "left" ? Qt.vector3d(0, 90, 0) : wall.edge === "right" ? Qt.vector3d(0, -90, 0) : wall.edge === "top" ? Qt.vector3d(90, 0, 0) : Qt.vector3d(-90, 0, 0)
  scale: Qt.vector3d(1, 1, 1)
  geometry: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: wall.wallGeometry.positions
    normals: wall.wallGeometry.normals
    uv0s: wall.wallGeometry.uvs
    indexes: wall.wallGeometry.indexes
  }
  materials: [
    PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      cullMode: wall.materialCullMode
      alphaMode: wall.materialAlphaMode
      alphaCutoff: wall.materialAlphaCutoff
      depthDrawMode: wall.depthWrite ? Material.AlwaysDepthDraw : Material.OpaqueOnlyDepthDraw
      opacity: wall.materialOpacity
      baseColor: wall.materialColor
      // A solid edge paints no capture at all; otherwise the wall reuses the
      // front cover's Texture (crop included, per-edge UVs in the mesh).
      baseColorMap: wall.solidColor ? null : wall.captureTexture
    }
  ]
}
