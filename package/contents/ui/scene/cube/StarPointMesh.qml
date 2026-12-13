/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Point-star panel mesh holder: one ProceduralMesh shared by every face
// through Cube.faceMesh, with source "" because custom geometry needs it.
// Zero-sized Item root: a Loader only loads Item-based components.

// starGeometry.js contract: one desktop folded over a star point; the crease
// (outer point) sits at z = 0 and the two flat halves end at the inner
// vertices, UVs 0.5 at the crease and 0/1 at the ends, CCW from outside, pixel
// units. Bad inputs answer empty arrays.

import QtQuick
import QtQuick3D.Helpers

import "../../domain/interior/starGeometry.js" as StarGeo

Item {
  id: starPointHolder

  visible: false
  width: 0
  height: 0

  property real faceWidth: 1
  property real faceHeight: 1
  property real pointDegrees: 150

  readonly property var panelGeometry: StarGeo.starPointPanelGeometry(faceWidth, faceHeight, pointDegrees)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: starPointHolder.panelGeometry.positions
    normals: starPointHolder.panelGeometry.normals
    uv0s: starPointHolder.panelGeometry.uvs
    indexes: starPointHolder.panelGeometry.indexes
  }
}
