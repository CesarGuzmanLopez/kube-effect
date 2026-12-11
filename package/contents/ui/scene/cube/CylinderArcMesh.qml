/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Cylinder arc mesh holder: ONE ProceduralMesh shared by every face through
// Model.geometry; Qt requires source "" when custom geometry is set.
// Zero-size Item root: a Loader only loads Item-based components.

// Helpers imported ONLY here: Cube loads this through a Loader, so a missing
// module fails the Loader alone and the faces keep the flat #Rectangle.

// arcGeometry.js contract: arc length exactly W or the texture compresses;
// isometric UVs (u = s/W, v = t/H, bottom-left origin), radial normals, CCW
// from outside; centred node, axis at (0, 0, -R).

// Faces differ only by position/eulerRotation.y: distinct transparent-pass
// sort centroids. The mesh rebuilds only when (faceWidth, faceHeight,
// radius) change.

import QtQuick
import QtQuick3D.Helpers

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/arcGeometry.js" as ArcGeo

Item {
  id: arcHolder

  visible: false
  width: 0
  height: 0

  // Bound by Cube.qml through the Loader; segments fixed at CYLINDER_SEGMENTS.
  property real faceWidth: 1
  property real faceHeight: 1
  property real radius: 0
  property int segments: Constants.CYLINDER_SEGMENTS

  // One object with the four arrays; the mesh reads them without re-running the trigonometry.
  readonly property var arcGeometry: ArcGeo.cylinderArcGeometry(faceWidth, faceHeight, radius, segments)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: arcHolder.arcGeometry.positions
    normals: arcHolder.arcGeometry.normals
    uv0s: arcHolder.arcGeometry.uvs
    indexes: arcHolder.arcGeometry.indexes
  }
}
