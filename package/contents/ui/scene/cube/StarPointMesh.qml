/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Point-star panel mesh holder: ONE ProceduralMesh shared by every face
// through Model.geometry (Qt requires source "" with custom geometry).
// Zero-size Item root: a Loader only loads Item-based components.

// starGeometry.js contract: one desktop folded over a star point. The crease
// (outer point) runs along local z = 0 and the two flat halves end at the
// inner vertices; UVs 0.5 at the crease and 0/1 at the ends, CCW from
// outside. Rebuilds on (W, H, point angle).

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
