/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Bent window mesh holder: one ProceduralMesh for a layered window, bent the
// way its face curves: a subdivided patch on the globe (lune mapping) and on
// the drum (phi = x/R), the two flat halves split at the crease on a star
// panel (layerGeometry's patch generators). UVs stay window-relative, so the
// capture crop still applies. A slab depth also builds the two extra meshes of
// a bent slab: the front cover (the patch pushed out along its vertex normals)
// and the edge rim (the boundary loop extruded to the same depth), both in the
// patch's own px pose.
//
// Helpers are imported only here; LayerQuad loads this through a Loader, so a
// missing module fails that loader alone and every layer falls back to its
// flat quad (still one capture per window).
//
// Zero-size Item root: a Loader only loads Item-based components.

import QtQuick
import QtQuick3D.Helpers

import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry

Item {
  id: layerQuadHolder

  visible: false
  width: 0
  height: 0

  // Window rect in face-local px and the face size, bound by LayerQuad.
  // windowWidth/windowHeight stand in for width/height, which are Item's own.
  property real faceX: 0
  property real faceY: 0
  property real windowWidth: 0
  property real windowHeight: 0
  property real faceWidth: 0
  property real faceHeight: 0
  // Surface the patch follows: "star", "sphere" or "cylinder".
  property string surface: "star"
  // Star panel: crease layout and fold angle.
  property bool pointPanels: false
  property real angleDegrees: 0
  // Curved faces: ball/drum radius and globe band half-span.
  property real radius: 0
  property real bandHalfSpan: 0

  readonly property var patch: {
    if (layerQuadHolder.surface === "sphere") {
      return LayerGeometry.globeLayerPatch({
        x: layerQuadHolder.faceX,
        y: layerQuadHolder.faceY,
        w: layerQuadHolder.windowWidth,
        h: layerQuadHolder.windowHeight
      }, {
        w: layerQuadHolder.faceWidth,
        h: layerQuadHolder.faceHeight
      }, {
        radius: layerQuadHolder.radius,
        halfSpan: layerQuadHolder.bandHalfSpan
      });
    }
    if (layerQuadHolder.surface === "cylinder") {
      return LayerGeometry.cylinderLayerPatch({
        x: layerQuadHolder.faceX,
        y: layerQuadHolder.faceY,
        w: layerQuadHolder.windowWidth,
        h: layerQuadHolder.windowHeight
      }, {
        w: layerQuadHolder.faceWidth,
        h: layerQuadHolder.faceHeight
      }, {
        radius: layerQuadHolder.radius
      });
    }
    return LayerGeometry.starLayerPatch({
      x: layerQuadHolder.faceX,
      y: layerQuadHolder.faceY,
      w: layerQuadHolder.windowWidth,
      h: layerQuadHolder.windowHeight
    }, {
      w: layerQuadHolder.faceWidth,
      h: layerQuadHolder.faceHeight
    }, {
      pointPanels: layerQuadHolder.pointPanels,
      angle: layerQuadHolder.angleDegrees
    });
  }

  // Window slab edge depth (px), bound by LayerQuad: 0 keeps the bent layer a
  // single patch. At > 0 the holder also builds the slab front cover and the
  // extruded edge rim, both in the patch's own px pose.
  property real thickness: 0
  // Edge walls of the patch: its boundary loop extruded along the vertex
  // normals (null while the slab is off, so nothing is built for flat windows).
  readonly property var rim: layerQuadHolder.thickness > 0 ? LayerGeometry.edgeRimPatch(layerQuadHolder.patch, layerQuadHolder.thickness) : null
  // Front cover: the same patch pushed out along its normals, same UV frame
  // and same pose (the caller only adds the rank offset).
  readonly property var patchShifted: layerQuadHolder.thickness > 0 ? LayerGeometry.patchOffset(layerQuadHolder.patch, layerQuadHolder.thickness) : null

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: layerQuadHolder.patch.positions
    normals: layerQuadHolder.patch.normals
    uv0s: layerQuadHolder.patch.uvs
    indexes: layerQuadHolder.patch.indexes
  }

  // Slab front cover mesh; empty (never null) while the slab is off.
  property ProceduralMesh frontMesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: layerQuadHolder.patchShifted !== null ? layerQuadHolder.patchShifted.positions : []
    normals: layerQuadHolder.patchShifted !== null ? layerQuadHolder.patchShifted.normals : []
    uv0s: layerQuadHolder.patchShifted !== null ? layerQuadHolder.patchShifted.uvs : []
    indexes: layerQuadHolder.patchShifted !== null ? layerQuadHolder.patchShifted.indexes : []
  }

  // Slab edge walls mesh; empty (never null) while the slab is off.
  property ProceduralMesh rimMesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: layerQuadHolder.rim !== null ? layerQuadHolder.rim.positions : []
    normals: layerQuadHolder.rim !== null ? layerQuadHolder.rim.normals : []
    uv0s: layerQuadHolder.rim !== null ? layerQuadHolder.rim.uvs : []
    indexes: layerQuadHolder.rim !== null ? layerQuadHolder.rim.indexes : []
  }
}
