/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Water mesh holder: ONE ProceduralMesh (a QQuick3DGeometry) shared by the
// real water Model and its floor mirror through Model.geometry. The PURE
// generator in waterGeometry.js keeps the polar grid + skirt on the live hull
// boundary; the arrays rebuild only when the bound inputs change (per animation
// tick while the water moves). QtQuick3D.Helpers is imported ONLY here: Water.qml
// loads this file through a Loader source URL (isolation), so a missing module
// fails this Loader alone, mesh stays null and the water paints nothing while
// the cube renders untouched. Zero-size Item root: a Loader only loads
// Item-based components.
//
// NOTE: the core QtQuick3D Geometry type is not creatable in QML and does not
// expose the addAttribute/setVertexData invokables in this Qt build, so the
// water follows the repo's verified ProceduralMesh pattern (capGeometry.js /
// arcGeometry.js) instead of raw buffer invokables.

import QtQuick
import QtQuick3D.Helpers

import "waterGeometry.js" as WaterGeometry

Item {
  id: waterHolder

  visible: false
  width: 0
  height: 0

  // Geometry inputs, bound by Water.qml through the Loader. The cross-section
  // follows the live hull: N-gon (apothem = faceDistance, sides) or disc
  // (radius = cylinderRadius). halfHeight guards the mesh mid-sync.
  property int sides: 4
  property real apothem: 0
  property real radius: 0
  property real halfHeight: 0
  property bool useDisc: false
  // Animation state from Water.qml's physics timer.
  property real levelY: 0
  property real tiltX: 0
  property real tiltZ: 0
  property real waveAmp: 0
  property real phase: 0
  property int rings: WaterGeometry.WATER_RINGS
  property int segments: WaterGeometry.WATER_SEGMENTS

  // One object with the arrays; the mesh reads them without re-running the trig.
  readonly property var waterGeometry: WaterGeometry.buildWaterMesh({
    sides: waterHolder.sides,
    apothem: waterHolder.apothem,
    radius: waterHolder.radius,
    useDisc: waterHolder.useDisc,
    halfHeight: waterHolder.halfHeight,
    levelY: waterHolder.levelY,
    tiltX: waterHolder.tiltX,
    tiltZ: waterHolder.tiltZ,
    waveAmp: waterHolder.waveAmp,
    phase: waterHolder.waveAmp > 0 ? waterHolder.phase : 0,
    rings: waterHolder.rings,
    segments: waterHolder.segments
  })

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: waterHolder.waterGeometry.positions
    normals: waterHolder.waterGeometry.normals
    uv0s: waterHolder.waterGeometry.uvs
    indexes: waterHolder.waterGeometry.indexes
  }

  // Jet inputs (inlet tap + overflow), bound by Water.qml. Each list holds
  // {azimuth, radius, width, topY, bottomY} ribbons; an empty list renders
  // nothing. One mesh per family keeps the node count low and lets the floor
  // mirror share them (zero extra rebuild/capture).
  property var tapJets: []
  property var overflowJets: []
  property real jetPhase: 0
  property real jetWobble: 2
  property int jetSegments: 8

  readonly property var tapGeometry: WaterGeometry.buildJetMesh(waterHolder.tapJets, waterHolder.jetPhase, waterHolder.jetWobble, waterHolder.jetSegments)
  readonly property var overflowGeometry: WaterGeometry.buildJetMesh(waterHolder.overflowJets, waterHolder.jetPhase, waterHolder.jetWobble, waterHolder.jetSegments)

  property ProceduralMesh tapMesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: waterHolder.tapGeometry.positions
    normals: waterHolder.tapGeometry.normals
    indexes: waterHolder.tapGeometry.indexes
  }
  property ProceduralMesh overflowMesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: waterHolder.overflowGeometry.positions
    normals: waterHolder.overflowGeometry.normals
    indexes: waterHolder.overflowGeometry.indexes
  }
}
