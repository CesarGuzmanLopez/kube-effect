/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Bent window mesh holder: one ProceduralMesh for a layered window, bent the
// way its face curves: a subdivided patch on the globe (lune mapping) and on
// the drum (phi = x/R), the two flat halves split at the crease on a star
// panel (layerGeometry's patch generators). UVs stay window-relative, so the
// capture crop still applies.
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
  // Curved faces: ball/drum radius, globe band half-span and face gap.
  property real radius: 0
  property real bandHalfSpan: 0
  property real faceGap: 0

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
        halfSpan: layerQuadHolder.bandHalfSpan,
        gap: layerQuadHolder.faceGap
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

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: layerQuadHolder.patch.positions
    normals: layerQuadHolder.patch.normals
    uv0s: layerQuadHolder.patch.uvs
    indexes: layerQuadHolder.patch.indexes
  }
}
