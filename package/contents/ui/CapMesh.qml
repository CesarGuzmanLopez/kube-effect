/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Cap mesh holder (ADR-027): ONE flat ProceduralMesh for both caps of the
// solid; the bottom cap reuses it on a node rotated 180 deg about Z. The
// PURE generators in capGeometry.js keep y = 0 vertices, +Y normals, CCW
// seen from +Y, centred UVs and no vertex past the face planes or corners;
// the arrays rebuild only when the inputs below change, never per frame.
// `useDisc` picks the silhouette without a second mesh: disc (radius =
// cylinderRadius, CYLINDER_SEGMENTS like the arc) over the drum, or the
// inscribed N-gon while the faces touch / face-corner pairs closed by
// straight gap chords once displacement separates them (ADR-027).
//
// Only cap holder importing QtQuick3D.Helpers, reached by CapsPair.qml
// through a Loader source URL (ADR-022/ADR-025 isolation): without the
// module only this Loader fails, capMesh stays null, both caps stay hidden
// and the cube renders untouched. Zero-size Item root: a Loader only loads
// Item-based components.

import QtQuick
import QtQuick3D.Helpers

import "constants.js" as Constants
import "capGeometry.js" as CapGeometry

Item {
  id: capHolder

  visible: false
  width: 0
  height: 0

  // Cap inputs, bound by CapsPair.qml through the Loader. Polygon branch:
  // sides + apothem (IS Cube.faceDistance) + faceWidth (IS Cube.faceSize.width,
  // keeps the ring on the face corners when displacement separates the faces).
  // Disc branch: radius (IS Cube.cylinderRadius). halfHeight gates the mesh:
  // while faceSize has not settled the cap renders nothing.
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
