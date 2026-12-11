/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Cap mesh holder: ONE flat ProceduralMesh for both caps; the bottom reuses
// it rotated 180 deg about Z. Arrays rebuild only when the inputs change,
// never per frame.

// capGeometry.js contract: y = 0 vertices, +Y normals, CCW seen from +Y,
// centred UVs, no vertex past the face planes or corners. useDisc picks the
// silhouette: disc (CYLINDER_SEGMENTS like the arc) or N-gon with gap chords.

// Only cap file importing QtQuick3D.Helpers, reached by CapsPair through a
// Loader (isolation). Zero-size Item root: a Loader only loads Item-based
// components.

import QtQuick
import QtQuick3D.Helpers

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/capGeometry.js" as CapGeometry

Item {
  id: capHolder

  visible: false
  width: 0
  height: 0

  // Cap inputs, bound by CapsPair through the Loader. Polygon: sides +
  // apothem + faceWidth (ring on the face corners under displacement).
  // Disc: radius. halfHeight guards: unsettled faceSize renders nothing.
  property int sides: 4
  property real apothem: 0
  property real faceWidth: 0
  property real radius: 0
  property real halfHeight: 0
  property int segments: Constants.CYLINDER_SEGMENTS
  // Follows cube.cylinderActive: disc over the drum, N-gon over the polygon.
  property bool useDisc: false

  // One object with the four arrays; the mesh reads them without re-running
  // the trigonometry.
  readonly property var capGeometry: useDisc ? CapGeometry.capDiscGeometry(radius, segments, halfHeight) : CapGeometry.capPolygonGeometry(apothem, faceWidth, sides, halfHeight)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: capHolder.capGeometry.positions
    normals: capHolder.capGeometry.normals
    uv0s: capHolder.capGeometry.uvs
    indexes: capHolder.capGeometry.indexes
  }
}
