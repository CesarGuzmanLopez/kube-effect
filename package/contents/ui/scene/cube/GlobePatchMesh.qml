/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Globe lune mesh holder: ONE ProceduralMesh shared by every face through
// Model.geometry; Qt requires source "" when custom geometry is set.
// Zero-size Item root: a Loader only loads Item-based components.

// Helpers imported ONLY here: Cube loads this through a Loader, so a missing
// module fails the Loader alone and the faces keep the flat #Rectangle.

// globeGeometry.js contract: equator node at the origin, sphere centre at
// (0, 0, -R), latitude span = lune half span (a quarter turn minus the polar
// cap share, so the band is NOT isometric and the desktop stretches on
// purpose); planar UVs (bottom-left origin), radial normals, CCW from
// outside. The poles are left to GlobeCapMesh; with the caps off the reserved
// polar area stays a hole (the band never grows into it). The mesh rebuilds
// on (W, H, R, N, share).

import QtQuick
import QtQuick3D.Helpers

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Item {
  id: globeHolder

  visible: false
  width: 0
  height: 0

  // Bound by Cube.qml through the Loader: width sets the longitude span,
  // the share the latitude span (band), radius the sphere.
  property real faceWidth: 1
  property real radius: 0
  // GlobeCapShare (% of the sphere area both caps take together).
  property int sharePercent: Constants.DEFAULT_GLOBE_CAP_SHARE
  // Face gap: the lune chord includes it, so the N lunes tile the equator
  // with no slit under the cap ring.
  property real gap: 0
  property int segmentsU: Constants.GLOBE_SEGMENTS_U
  property int segmentsV: 16

  // One object with the four arrays; the mesh reads them without re-running the trigonometry.
  readonly property var globeGeometry: GlobeGeo.globeLuneGeometry(faceWidth, radius, segmentsU, segmentsV, gap, sharePercent)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: globeHolder.globeGeometry.positions
    normals: globeHolder.globeGeometry.normals
    uv0s: globeHolder.globeGeometry.uvs
    indexes: globeHolder.globeGeometry.indexes
  }
}
