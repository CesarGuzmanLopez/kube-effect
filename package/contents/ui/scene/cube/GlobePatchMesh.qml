/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Globe lune mesh holder: one ProceduralMesh shared by every face through
// Cube.faceMesh, with source "" because custom geometry needs it. Zero-sized
// Item root: a Loader only loads Item-based components.

// Helpers imported ONLY here: Cube loads this through a Loader, so a missing
// module fails the Loader alone and the faces keep the flat #Rectangle.

// globeGeometry.js contract: equator node at the origin, sphere centre at
// (0, 0, -R), latitude span = lune half span (a quarter turn minus the polar
// cap share, so the band is deliberately not isometric and the desktop
// stretches); planar UVs from the bottom-left, radial normals, CCW from
// outside, pixel units. The poles belong to GlobeCapMesh: with a cap off its
// polar area stays a hole. Bad inputs answer empty arrays.

import QtQuick
import QtQuick3D.Helpers

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Item {
  id: globeHolder

  visible: false
  width: 0
  height: 0

  // Bound by Cube.qml through the Loader: faceWidth sets the longitude
  // span, sharePercent the latitude span, radius the sphere. The gap lives in
  // the radius (R = N(W + g)/2pi), so the lune spans W/R and the slit stays.
  property real faceWidth: 1
  property real radius: 0
  // GlobeCapShare (% of the sphere area both caps take together).
  property int sharePercent: Constants.DEFAULT_GLOBE_CAP_SHARE
  property int segmentsU: Constants.GLOBE_SEGMENTS_U
  // Latitude rows of the band, fixed: the band's rows are interior strips, not
  // a silhouette edge (its rim is shared with a cap ring, whose columns it
  // matches), so a constant 5 deg step is invisible at the factory share. Only
  // a GlobeCapShare of 0 (no polar area, the band reaches the poles) turns
  // them into the polar outline; that costs ~3.7 px of facet at a 3 desktop
  // radius and is accepted rather than paying 27 rows on every sphere.
  property int segmentsV: 16

  readonly property var globeGeometry: GlobeGeo.globeLuneGeometry(faceWidth, radius, segmentsU, segmentsV, sharePercent)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: globeHolder.globeGeometry.positions
    normals: globeHolder.globeGeometry.normals
    uv0s: globeHolder.globeGeometry.uvs
    indexes: globeHolder.globeGeometry.indexes
  }
}
