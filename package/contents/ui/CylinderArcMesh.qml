/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Cylinder arc mesh holder (ADR-025): ONE ProceduralMesh shared by every face
// through Model.geometry; Qt requires source "" when custom geometry is set.
// QtQuick3D.Helpers is imported ONLY here: Cube.qml loads this file through a
// Loader source URL (ADR-022), so a missing module fails the Loader alone and
// the faces keep the flat #Rectangle. Zero-size Item root: a Loader only loads
// Item-based components. ArcGeo.cylinderArcGeometry() data: the arc measures
// exactly W on the surface or the texture compresses; isometric UVs (u = s/W,
// v = t/H, #Rectangle bottom-left origin), radial normals, CCW winding seen
// from outside. Arc centred on its own node (axis at (0, 0, -R)); faces differ
// only by position/eulerRotation.y, so each has a distinct transparent-pass
// sort centroid (ADR-026). Bound arrays: the mesh rebuilds only when
// (faceWidth, faceHeight, radius) change.

import QtQuick
import QtQuick3D.Helpers

import "constants.js" as Constants
import "arcGeometry.js" as ArcGeo

Item {
  id: arcHolder

  visible: false
  width: 0
  height: 0

  // Bound by Cube.qml through the Loader; segments fixed at CYLINDER_SEGMENTS (ADR-002).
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
