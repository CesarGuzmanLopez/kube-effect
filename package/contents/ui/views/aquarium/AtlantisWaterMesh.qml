/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis silhouette mesh holder: ONE ProceduralMesh shared by the water
// sheet (flat grid with wall attenuation baked into UV1 for the vertex
// shader) and the seabed (static relief, displaced once). Buffers rebuild
// only on geometry/LOD/wall change; the swell itself runs on the GPU.
// QtQuick3D.Helpers lives only here, behind the Loaders; the zero-size Item
// root is what a Loader can load.

import QtQuick
import QtQuick3D.Helpers

import "../../domain/aquarium/atlantisWater.js" as WaterDynamics
import "../../domain/aquarium/atlantisSubstrate.js" as Substrate

Item {
  id: waterMeshHolder

  visible: false
  width: 0
  height: 0

  // Silhouette inputs, bound by AtlantisWater / AtlantisSeabed.
  property int sides: 4
  property real apothem: 0
  property real radius: 0
  property real halfHeight: 0
  property int segments: 12
  property int rings: 6
  property bool useDisc: false
  // Tank floor footprint from floorGeometry.tankFootprint ({ radius, star }):
  // either star's 2N outline replaces the N-gon/disc so sand and snow follow
  // the caps. Null on the water sheet, which keeps the wall silhouette.
  property var footprint: null
  // Seabed: static relief (displaced once); water: flat grid.
  property bool relief: false
  property int reliefSeed: 0

  // Water wall mask inputs (the seabed leaves them unused): the sheet walls
  // and the attenuation band width, baked into UV1.x at rebuild.
  property real marginWall: 0
  property var walls: null

  // The footprint wins on the relief sheets, the water grid stays on the wall:
  // star (both layouts) fans out its 2N outline, a disc uses the footprint
  // radius, an N-gon keeps its circumradius (the wall planes are the clip).
  readonly property bool hasFootprint: relief && footprint !== null && footprint !== undefined
  readonly property bool floorStar: hasFootprint && footprint.star !== null
  readonly property bool floorDisc: hasFootprint ? footprint.star === null && useDisc : useDisc
  readonly property real floorRadius: hasFootprint && (floorStar || floorDisc) ? footprint.radius : useDisc ? radius : apothem / Math.cos(Math.PI / Math.max(3, sides))
  readonly property var baseGeometry: relief ? Substrate.substrateGeometry(floorRadius, 24, halfHeight, reliefSeed, sides, 0, floorDisc, floorStar ? footprint.star : null) : WaterDynamics.waterGridGeometry(sides, apothem, radius, useDisc, rings, segments)

  // Shared solid geometry bindings (water and seabed configure identically):
  // the interior wall, never a per-shape radius.
  function bindSolid(s) {
    sides = Qt.binding(() => s.geometryCount);
    apothem = Qt.binding(() => s.wallRadius);
    radius = Qt.binding(() => s.wallRadius);
    halfHeight = Qt.binding(() => s.wallHalfHeight);
    useDisc = Qt.binding(() => s.cylinderActive === true);
  }

  function rebuild() {
    const g = waterMeshHolder.baseGeometry;
    mesh.positions = g.positions;
    mesh.normals = g.normals;
    mesh.uv0s = g.uvs;
    mesh.indexes = g.indexes;
    if (waterMeshHolder.relief) {
      mesh.uv1s = [];
      return;
    }
    const uv1s = [];
    for (let i = 0; i < g.positions.length; i++) {
      const p = g.positions[i];
      uv1s.push(Qt.vector2d(WaterDynamics.wallAttenuation(p.x, p.z, waterMeshHolder.walls, waterMeshHolder.marginWall), 0));
    }
    mesh.uv1s = uv1s;
  }

  onBaseGeometryChanged: waterMeshHolder.rebuild()
  onWallsChanged: waterMeshHolder.rebuild()
  onMarginWallChanged: waterMeshHolder.rebuild()
  Component.onCompleted: waterMeshHolder.rebuild()

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: []
    normals: []
    uv0s: []
    uv1s: []
    indexes: []
  }
}
