/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Falling snow of the Christmas snow globe: a FIXED pool of tiny unlit spheres
// (one per flake, up to 80 at density 100). The state is plain numbers in
// snowfall.js; this file only registers the nodes and writes their positions
// from the aquarium clock (Interior.tickAll), so nothing here owns a timer.
// `disturbance` (a fast cube spin) speeds the whole flurry up and is what
// makes the globe look shaken; landed flakes feed a thin snow cap on the
// ground that grows while the snow falls and melts back slowly.

// qmllint: solid is Cube at runtime (declared Node).
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "snowfall.js" as Snow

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
  // Mirror copy fade (Interior.mirrorOpacity): the reflection of the snow is a
  // faint picture, not a second opaque globe.
  property real mirrorStrength: 1
  readonly property real fade: Math.max(0, Math.min(1, snow.mirrorStrength))

  onActiveChanged: snow.rebuild()
  onSeedChanged: snow.rebuild()
  onDensityChanged: snow.rebuild()
  Component.onCompleted: snow.rebuild()

  // Only the DATA is rebuilt here: the nodes belong to the Repeater3D (it
  // creates and destroys the delegates with the model and they register
  // themselves). Clearing flakeNodes here would forget live delegates and the
  // flakes would stay invisible.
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

  // One clock tick: physics, accumulation and the node writes, in that order.
  function tick(dt) {
    const state = snow.flakeState;
    if (state.length === 0) {
      return;
    }
    const r = Snow.step(state, dt, snow.disturbance, snow.inradius, snow.topY, snow.floorY, snow.draw);
    // The settled cap IS the resting pile: its share of the pool drives the
    // white sheet on the ground, so accumulation reads at a glance.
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

  // One flake: a 2-4 px unlit sphere. Cheap enough for 80 of them and reads as
  // snow against any wallpaper.
  // One crystal: a billboarded quad with the generated six-arm sprite. The
  // billboard euler is ONE binding on the camera quaternion (every flake reads
  // the same value), and each flake carries its own size from the state, so
  // the flurry mixes small and large crystals instead of uniform dots.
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

  // Camera-facing pose, computed once per camera change (the bubble pattern).
  readonly property vector3d billboardEuler: {
    const n = snow.solid.interiorCameraRotation.times(Qt.vector3d(0, 0, 1)); // qmllint disable missing-property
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
      source: Qt.resolvedUrl("../" + Snow.SPRITE)
    }
    // A touch over 1: the sprite is mostly thin arms, and at 10-20 px the
    // crystal needs density to read against a pale ground.
    opacity: 0.95 * snow.fade
  }

  // Settled snow cap: a thin sheet on the ground that fades in as flakes land
  // (the accumulation) and melts back when the fall stops.
  Model {
    visible: snow.active && snow.settled > 0.01
    source: "#Rectangle"
    eulerRotation: Qt.vector3d(-90, 0, 0)
    // The cap RISES a few units with the settled share: a pile, not a decal.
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
