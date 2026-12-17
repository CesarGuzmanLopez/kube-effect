/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Cap mesh holder: ONE flat ProceduralMesh for both caps; the bottom reuses
// it rotated 180 deg about Z. Arrays rebuild only when the inputs change,
// never per frame.

// capGeometry.js contract: y = 0 vertices, +Y normals, CCW seen from +Y,
// planar UVs, no vertex past the face planes or corners. The silhouette is
// the drum lid (rim on the wall's own arc columns, watertight seam), the
// plain disc (CAP_DISC_SEGMENTS, the floor plate), the folded-star gear (ring
// corners + crease), the point-star outline (outer points + notches) or the
// N-gon with gap chords.

// Only cap file importing QtQuick3D.Helpers; CapsPair and Floor reach it
// through a Loader (isolation). Zero-size Item root: a Loader only loads
// Item-based components.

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
  // Columns per face of the drum lid, same count as the arc mesh.
  property int segments: Constants.CYLINDER_SEGMENTS
  // Follows cube.cylinderActive: disc over the drum, N-gon over the polygon.
  property bool useDisc: false
  // Drum lid only (CapsPair sets it with useDisc): the rim columns follow the
  // wall arcs so the two meshes share their bottom edge. The floor plate
  // leaves it off and gets a plain disc with no wall to follow.
  property bool discFollowsWall: false
  // Folded star (3-4 desktops and odd counts): the lid walks the folded wall
  // (crease gearInner, panel corner gearCorner at gearCornerAngle) and closes
  // the gap up to the ring vertex (gearOuter).
  property bool useGear: false
  property real gearOuter: 0
  property real gearInner: 0
  // Panel corner of the folded star: the lid follows the glass there and
  // closes the gap up to the ring vertex.
  property real gearCorner: 0
  property real gearCornerAngle: 0
  // Point star (even counts 6+): the lid is the 2N-vertex outline itself, so
  // it follows the walls instead of a disc inscribed at the tank.
  property bool useStar: false
  property real starOuter: 0
  property real starInner: 0
  property int starPoints: 0

  // One object with the four arrays; the mesh reads them without re-running
  // the trigonometry.
  readonly property var capGeometry: useDisc ? (discFollowsWall ? CapGeometry.capDrumGeometry(radius, faceWidth, sides, segments, halfHeight) : CapGeometry.capDiscGeometry(radius, Constants.CAP_DISC_SEGMENTS, halfHeight)) : useGear ? CapGeometry.capGearGeometry(gearInner, gearOuter, gearCorner, gearCornerAngle, sides, halfHeight) : useStar ? CapGeometry.capStarGeometry(starOuter, starInner, starPoints, halfHeight) : CapGeometry.capPolygonGeometry(apothem, faceWidth, sides, halfHeight)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: capHolder.capGeometry.positions
    normals: capHolder.capGeometry.normals
    uv0s: capHolder.capGeometry.uvs
    indexes: capHolder.capGeometry.indexes
  }
}
