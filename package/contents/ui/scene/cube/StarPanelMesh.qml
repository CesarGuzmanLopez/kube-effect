/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Star panel mesh holder: one ProceduralMesh shared by every face through
// Cube.faceMesh, with source "" because custom geometry needs it. Zero-sized
// Item root: a Loader only loads Item-based components.

// starGeometry.js contract: outer edges on the panel plane, crease `depth`
// behind them (inverted V, the point faces the axis); UVs 0.5 at the crease
// and 0/1 at the ends, CCW from outside, pixel units. Bad inputs answer empty
// arrays.

import QtQuick
import QtQuick3D.Helpers

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/starGeometry.js" as StarGeo

Item {
  id: starHolder

  visible: false
  width: 0
  height: 0

  property real faceWidth: 1
  property real faceHeight: 1
  property real tentDegrees: Constants.STAR_TENT_DEG

  readonly property var panelGeometry: StarGeo.starPanelGeometry(faceWidth, faceHeight, tentDegrees)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: starHolder.panelGeometry.positions
    normals: starHolder.panelGeometry.normals
    uv0s: starHolder.panelGeometry.uvs
    indexes: starHolder.panelGeometry.indexes
  }
}
