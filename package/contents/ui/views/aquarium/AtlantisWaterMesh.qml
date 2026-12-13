/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis silhouette mesh holder: ONE ProceduralMesh shared by the water
// sheet (flat grid + swell) and the seabed (static relief displaced once).
// Buffers rebuild only on geometry/LOD change; the tick writes in place.

// QtQuick3D.Helpers lives ONLY here, behind the Loaders (isolation).
// Zero-size Item root: a Loader only loads Item-based components.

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
  // Seabed / snow ground: the tank floor footprint from
  // floorGeometry.tankFootprint ({ radius, star }). Either star's outline
  // (point lid or folded gear) replaces the N-gon/disc so the sand and the
  // snow follow the same 2N polygon as the caps. Null on the water sheet,
  // which keeps its own wall grid; null keeps the wall-based silhouette.
  property var footprint: null
  // Seabed: static relief (displaced once); water: flat grid + swell.
  property bool relief: false
  property int reliefSeed: 0

  // Water swell inputs (the seabed leaves waveAmp 0).
  property real waveTime: 0
  property real waveAmp: 0
  property real waveSpeed: 0.5
  property real marginWall: 0
  property real bottomLocal: 0
  property real surfaceLocal: 0
  property real marginY: 0
  property var walls: null

  readonly property real diameter: useDisc ? radius * 2 : (sides >= 3 ? apothem / Math.cos(Math.PI / sides) * 2 : 0)
  readonly property var comp: WaterDynamics.waveComponents(diameter, waveAmp, waveSpeed)

  // The footprint wins on the relief sheets; the water grid stays on the wall.
  // Star (both layouts): the 2N outline, drawn as a radial fan of that polygon.
  // Disc (drum/globe): the footprint radius. N-gon (polygon): the wall planes
  // stay the clip, so the grid keeps its circumradius.
  readonly property bool hasFootprint: relief && footprint !== null && footprint !== undefined
  readonly property bool floorStar: hasFootprint && footprint.star !== null
  readonly property bool floorDisc: hasFootprint ? footprint.star === null && useDisc : useDisc
  readonly property real floorRadius: hasFootprint && (floorStar || floorDisc) ? footprint.radius : useDisc ? radius : apothem / Math.cos(Math.PI / Math.max(3, sides))
  readonly property var baseGeometry: relief ? Substrate.substrateGeometry(floorRadius, 24, halfHeight, reliefSeed, sides, 0, floorDisc, floorStar ? footprint.star : null) : WaterDynamics.waterGridGeometry(sides, apothem, radius, useDisc, rings, segments)

  property var pre: null
  property var posBuf: []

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
    const n = g.positions.length;
    const xs = [];
    const zs = [];
    const dots = [];
    const atten = [];
    const comp = waterMeshHolder.comp;
    for (let i = 0; i < n; i++) {
      const p = g.positions[i];
      xs.push(p.x);
      zs.push(p.z);
      const d = [];
      for (let c = 0; c < comp.length; c++) {
        d.push(comp[c].dx * p.x + comp[c].dz * p.z);
      }
      dots.push(d);
      atten.push(WaterDynamics.wallAttenuation(p.x, p.z, waterMeshHolder.walls, waterMeshHolder.marginWall));
    }
    waterMeshHolder.pre = {
      xs: xs,
      zs: zs,
      dots: dots,
      atten: atten
    };
    waterMeshHolder.posBuf = g.positions.slice();
    mesh.positions = waterMeshHolder.posBuf;
    mesh.normals = g.normals;
    mesh.uv0s = g.uvs;
    mesh.indexes = g.indexes;
  }

  onBaseGeometryChanged: waterMeshHolder.rebuild()
  onWallsChanged: waterMeshHolder.rebuild()
  onCompChanged: waterMeshHolder.retune()
  Component.onCompleted: waterMeshHolder.rebuild()

  // Amplitude/speed-only change: xs/zs, dots and wall attenuation are
  // amplitude-independent, the buffers stay valid and the next updateWaves
  // samples the new component table. Only a pre-first-build state rebuilds.
  function retune() {
    if (waterMeshHolder.pre === null) {
      waterMeshHolder.rebuild();
    }
  }

  // One water animation step: vertical swell only (no lateral deformation),
  // wall-attenuated, clamped inside the water column. Static for the seabed.
  function updateWaves() {
    if (waterMeshHolder.relief) {
      return;
    }
    const pre = waterMeshHolder.pre;
    if (pre === null) {
      return;
    }
    const comp = waterMeshHolder.comp;
    const t = waterMeshHolder.waveTime;
    const buf = waterMeshHolder.posBuf;
    for (let i = 0; i < pre.xs.length; i++) {
      const w = pre.atten[i];
      const h = WaterDynamics.waveHeight(pre.dots[i], t, comp) * w;
      const y = WaterDynamics.clampWaveY(h, waterMeshHolder.bottomLocal, waterMeshHolder.surfaceLocal, waterMeshHolder.marginY);
      buf[i] = Qt.vector3d(pre.xs[i], y, pre.zs[i]);
    }
    mesh.positions = buf;
  }

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: []
    normals: []
    uv0s: []
    indexes: []
  }
}
