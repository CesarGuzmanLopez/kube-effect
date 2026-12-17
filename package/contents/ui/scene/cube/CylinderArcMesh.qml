/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Cylinder arc mesh holder: one ProceduralMesh shared by every face through
// Cube.faceMesh, with source "" because custom geometry needs it. Zero-sized
// Item root: a Loader only loads Item-based components.

// Helpers imported ONLY here: CubeMeshBank loads this through a Loader, so a
// missing module fails the Loader alone and the faces keep the flat #Rectangle.

// arcGeometry.js contract: arc length exactly W or the texture compresses;
// UVs u = s/W, v = t/H from the bottom-left, radial normals, CCW from
// outside; node centred, drum axis at (0, 0, -R), pixel units. Bad inputs
// answer empty arrays.

import QtQuick
import QtQuick3D.Helpers

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/arcGeometry.js" as ArcGeo

Item {
  id: arcHolder

  visible: false
  width: 0
  height: 0

  // Bound by CubeMeshBank through the Loader.
  property real faceWidth: 1
  property real faceHeight: 1
  property real radius: 0
  property int segments: Constants.CYLINDER_SEGMENTS

  readonly property var arcGeometry: ArcGeo.cylinderArcGeometry(faceWidth, faceHeight, radius, segments)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: arcHolder.arcGeometry.positions
    normals: arcHolder.arcGeometry.normals
    uv0s: arcHolder.arcGeometry.uvs
    indexes: arcHolder.arcGeometry.indexes
  }
}
