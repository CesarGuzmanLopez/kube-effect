/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Falling snow of the Christmas snow globe: a FIXED pool of tiny unlit spheres
// (one per flake, up to 80 at density 100). The state is plain numbers in
// snowfall.js; this file only registers the nodes and writes their positions
// from the aquarium clock (Interior.tickAll), so nothing here owns a timer.
// `disturbance` (a fast cube spin) speeds the whole flurry up and is what
// makes the globe look shaken; landed flakes feed a thin snow cap on the
// ground that grows while the snow falls and melts back slowly.

import QtQuick
import QtQuick3D

import "snowfall.js" as Snow

// qmllint: solid is Cube at runtime (declared Node).
// qmllint disable missing-property

Node {
  id: snow

  required property Node solid
  property bool active: false
  property int density: Snow.DEFAULT_DENSITY
  property real disturbance: 0
  property int seed: 0

  readonly property real inradius: snow.solid.cylinderActive === true ? snow.solid.cylinderRadius : snow.solid.faceDistance
  readonly property real halfY: snow.solid.faceSize.height / 2
  readonly property real topY: snow.halfY - 10
  readonly property real floorY: -snow.halfY + 6
  readonly property int flakeCount: Snow.flakeCount(snow.density)

  // Flake data (plain numbers) and the live nodes, both owned here.
  property var flakeState: []
  property var flakeNodes: []
  property var draw: null
  // Settled snow cap, 0..1: grows with the flakes that land, melts slowly.
  property real settled: 0

  onActiveChanged: snow.rebuild()
  onSeedChanged: snow.rebuild()
  onDensityChanged: snow.rebuild()
  onFlakeCountChanged: snow.rebuild()
  Component.onCompleted: snow.rebuild()

  function rebuild() {
    snow.flakeNodes = [];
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

  // One clock tick: physics, accumulation and the node writes, in that order.
  function tick(dt) {
    const state = snow.flakeState;
    if (state.length === 0) {
      return;
    }
    const landed = Snow.step(state, dt, snow.disturbance, snow.inradius, snow.topY, snow.floorY, snow.draw);
    if (landed > 0) {
      snow.settled = Math.min(1, snow.settled + landed * 0.006);
    }
    snow.settled = Math.max(0, snow.settled - dt * 0.02);
    for (let i = 0; i < state.length; ++i) {
      const node = snow.flakeNodes[i];
      if (node === null || node === undefined) {
        continue;
      }
      const f = state[i];
      node.position = Qt.vector3d(Snow.swayX(f), f.y, Snow.swayZ(f));
    }
  }

  // One flake: a 2-4 px unlit sphere. Cheap enough for 80 of them and reads as
  // snow against any wallpaper.
  Repeater3D {
    model: snow.active ? snow.flakeCount : 0
    delegate: Model {
      required property int index
      source: "#Sphere"
      pickable: false
      castsShadows: false
      receivesShadows: false
      scale: Qt.vector3d(0.04, 0.04, 0.04)
      materials: snowMaterial
      Component.onCompleted: snow.register(index, this)
      Component.onDestruction: snow.unregister(index, this)
    }
  }

  PrincipledMaterial {
    id: snowMaterial
    lighting: PrincipledMaterial.NoLighting
    baseColor: "#f4f8ff"
    alphaMode: PrincipledMaterial.Blend
    opacity: 0.92
  }

  // Settled snow cap: a thin sheet on the ground that fades in as flakes land
  // (the accumulation) and melts back when the fall stops.
  Model {
    visible: snow.active && snow.settled > 0.01
    source: "#Rectangle"
    eulerRotation: Qt.vector3d(-90, 0, 0)
    position: Qt.vector3d(0, snow.floorY + 1, 0)
    scale: Qt.vector3d(snow.inradius * 1.9 / 100, snow.inradius * 1.9 / 100, 1)
    pickable: false
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      baseColor: "#eef4ff"
      alphaMode: PrincipledMaterial.Blend
      opacity: 0.55 * snow.settled
    }
  }
}
