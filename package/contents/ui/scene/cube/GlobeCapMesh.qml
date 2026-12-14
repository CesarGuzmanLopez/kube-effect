/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Globe cap mesh holder: one ProceduralMesh shared by both caps (the bottom
// is the same geometry turned 180 deg). Zero-sized Item root: a Loader only
// loads Item-based components.

// Helpers imported ONLY here: CapsPair loads this through a Loader, so a
// missing module fails the Loader alone and the caps stay hidden.

// globeGeometry.js contract: sphere ring from the lune edge to the pole,
// centred on the sphere centre, radial normals, equirectangular UVs (v = 0 on
// the lune edge, 1 at the pole).

import QtQuick
import QtQuick3D.Helpers

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Item {
  id: capHolder

  visible: false
  width: 0
  height: 0

  // Bound by CapsPair through the Loader.
  property real radius: 0
  // Latitude half-span of the desktop band: the cap ring starts on that edge.
  property real halfSpan: 0
  // Lune width and count: the ring columns follow the lune spans (watertight
  // seam) while the ring still closes the whole turn.
  property real faceWidth: 1
  property int count: 1
  property int columns: Constants.GLOBE_SEGMENTS_U
  // Rows from the band edge to the pole: CapsPair binds them from the cap plan
  // (the facet must stay sub-pixel whatever GlobeCapShare is). 16 is only the
  // placeholder for the unbound holder; production never draws this value.
  property int segmentsV: 16
  // Either side on draws the ring; both off answers empty arrays and each
  // reserved polar area stays a hole.
  property bool capsOn: true

  readonly property var capGeometry: GlobeGeo.globeCapGeometry(radius, halfSpan, faceWidth, count, columns, segmentsV, capsOn)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: capHolder.capGeometry.positions
    normals: capHolder.capGeometry.normals
    uv0s: capHolder.capGeometry.uvs
    indexes: capHolder.capGeometry.indexes
  }
}
