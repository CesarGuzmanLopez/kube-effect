/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Falling snow: a fixed pool of billboarded sprite quads (up to 120 at density
// 100). Physics live in snowfall.js; this file registers nodes and writes
// positions. A fast spin speeds the flurry up; landed flakes build a settled
// cap that melts back. No timer here: the aquarium clock ticks it.

// qmllint: volume is the solid port.
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/christmas/snowfall.js" as Snow
import "../../domain/common/lod.js" as Lod
import "../../scene/cube"
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Node {
  id: snow

  required property VolumePort volume
  property bool active: false
  property int density: Snow.DEFAULT_DENSITY
  property real disturbance: 0
  property int seed: 0
  // LowQuality LOD (lod.js): halves the pooled flakes; default false keeps
  // the exact Snow.flakeCount(density) count.
  property bool lowQuality: false

  // On the globe snow falls in the equatorial band (globeGeometry.js owns its
  // floor and radius); other shapes keep the whole interior column.
  readonly property bool sphere: snow.volume.globeActive === true
  // Interior half height: the band edge on the sphere. Only the flat shapes
  // read it (the sphere uses the band floor and its mirror for topY), but it
  // stays one notion of the interior column for every shape.
  readonly property real halfY: snow.sphere ? GlobeGeo.globeBandHalfHeight(snow.volume.globeRadius, snow.volume.globeCapShare) : snow.volume.wallHalfHeight
  // Horizontal extent: the tank footprint (Cube.tankShape), so flakes spawn on
  // the same inset disc as the snow ground instead of on the band mesh.
  readonly property real inradius: snow.sphere ? snow.volume.tankShape.radius : snow.volume.wallRadius
  readonly property real floorY: snow.sphere ? GlobeGeo.globeBandY(snow.volume.globeRadius) + 6 : -snow.halfY + 6
  readonly property real topY: snow.sphere ? -GlobeGeo.globeBandY(snow.volume.globeRadius) - 10 : snow.halfY - 10
  readonly property int flakeCount: Lod.snowCountFor(Snow.flakeCount(snow.density), snow.volume.faceSize.width, snow.volume.faceSize.height, snow.lowQuality)

  // Flake data (plain numbers) and the live nodes.
  property var flakeState: []
  property var flakeNodes: []
  property var draw: null
  // Settled cap, 0..1: grows with landing flakes, melts slowly.
  property real settled: 0
  // Mirror fade: the reflection is a faint copy, not a second opaque globe.
  property real mirrorStrength: 1
  readonly property real fade: Math.max(0, Math.min(1, snow.mirrorStrength))

  onActiveChanged: snow.rebuild()
  onSeedChanged: snow.rebuild()
  onDensityChanged: snow.rebuild()
  onLowQualityChanged: snow.rebuild()
  onFlakeCountChanged: snow.rebuild()
  Component.onCompleted: snow.rebuild()

  // Data only: the Repeater3D delegates register themselves, so flakeNodes is
  // left alone here.
  function rebuild() {
    if (!snow.active || snow.flakeCount <= 0) {
      snow.flakeState = [];
      snow.settled = 0;
      return;
    }
    snow.draw = Snow.lcg(snow.seed);
    snow.flakeState = Snow.makeState(snow.seed, snow.flakeCount, snow.inradius, snow.topY, snow.floorY);
    snow.settled = 0;
  }

  function register(index, node) {
    const nodes = snow.flakeNodes.slice();
    nodes[index] = node;
    snow.flakeNodes = nodes;
  }

  function unregister(index, node) {
    if (snow.flakeNodes[index] !== node) {
      return;
    }
    const nodes = snow.flakeNodes.slice();
    nodes[index] = null;
    while (nodes.length > 0 && nodes[nodes.length - 1] === null) {
      nodes.pop();
    }
    snow.flakeNodes = nodes;
  }

  // One clock tick: physics, accumulation, then the node writes.
  function tick(dt) {
    const state = snow.flakeState;
    if (state.length === 0) {
      return;
    }
    const r = Snow.step(state, dt, snow.disturbance, snow.inradius, snow.topY, snow.floorY, snow.draw);
    // Cap share = resting flakes of the pool.
    snow.settled = state.length > 0 ? r.resting / state.length : 0;
    for (let i = 0; i < state.length; ++i) {
      const node = snow.flakeNodes[i];
      if (node === null || node === undefined) {
        continue;
      }
      const f = state[i];
      node.position = Qt.vector3d(Snow.swayX(f), f.y, Snow.swayZ(f));
    }
  }

  // One flake: a billboarded quad, all sharing one camera-quaternion binding;
  // each carries its own size from the state.
  Repeater3D {
    model: snow.active ? snow.flakeCount : 0
    delegate: Node {
      id: flakeRoot
      required property int index
      readonly property var flake: snow.flakeState[index] !== undefined ? snow.flakeState[index] : null
      eulerRotation: snow.billboardEuler
      Model {
        source: "#Rectangle"
        pickable: false
        castsShadows: false
        receivesShadows: false
        scale: Qt.vector3d((flakeRoot.flake !== null ? flakeRoot.flake.size : 12) / 100, (flakeRoot.flake !== null ? flakeRoot.flake.size : 12) / 100, 1)
        materials: snowMaterial
      }
      Component.onCompleted: snow.register(index, flakeRoot)
      Component.onDestruction: snow.unregister(index, flakeRoot)
    }
  }

  // Camera-facing pose, computed once per camera change.
  readonly property vector3d billboardEuler: {
    if (!snow.active) {
      return Qt.vector3d(0, 0, 0);
    }
    const n = snow.volume.interiorCameraRotation.times(Qt.vector3d(0, 0, 1)); // qmllint disable missing-property
    const yaw = Math.atan2(n.x, n.z) * 180 / Math.PI;
    const pitch = -Math.asin(Math.max(-1, Math.min(1, n.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }

  PrincipledMaterial {
    id: snowMaterial
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Blend
    baseColorMap: Texture {
      source: snow.active ? Qt.resolvedUrl("../../../" + Snow.SPRITE) : ""
      minFilter: Texture.Linear
      magFilter: Texture.Linear
      mipFilter: Texture.Linear
      generateMipmaps: true
    }
    opacity: 0.95 * snow.fade
  }

  Model {
    visible: snow.active && snow.settled > 0.01
    source: "#Rectangle"
    eulerRotation: Qt.vector3d(-90, 0, 0)
    // The cap rises by the settled share, building a pile.
    position: Qt.vector3d(0, snow.floorY + 1 + 8 * snow.settled, 0)
    scale: Qt.vector3d(snow.inradius * 1.9 / 100, snow.inradius * 1.9 / 100, 1)
    pickable: false
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      baseColor: "#eef4ff"
      alphaMode: PrincipledMaterial.Blend
      opacity: 0.75 * snow.settled * snow.fade
    }
  }
}
