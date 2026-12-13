/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Falling snow of the snow globe: a fixed pool of billboarded quads with the
// six-arm sprite (up to 120 at density 100). Physics live in snowfall.js;
// this file registers nodes and writes positions from the aquarium clock.

// Disturbance (a fast spin) speeds the flurry up; landed flakes grow a
// settled cap that melts back slowly. Nothing here owns a timer.

// qmllint: solid is Cube at runtime (declared Node).
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/christmas/snowfall.js" as Snow
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Node {
  id: snow

  required property Node solid
  property bool active: false
  property int density: Snow.DEFAULT_DENSITY
  property real disturbance: 0
  property int seed: 0

  // Snow falls in the equatorial band on the globe (globeGeometry.js owns its
  // floor and radius), so the flurry never leaves the ball; other shapes keep
  // the whole interior column.
  readonly property bool sphere: snow.solid.globeActive === true
  readonly property real halfY: snow.solid.wallHalfHeight
  readonly property real inradius: snow.sphere ? GlobeGeo.globeBandRadius(snow.solid.globeRadius) : snow.solid.wallRadius
  readonly property real floorY: snow.sphere ? GlobeGeo.globeBandY(snow.solid.globeRadius) + 6 : -snow.halfY + 6
  readonly property real topY: snow.sphere ? -GlobeGeo.globeBandY(snow.solid.globeRadius) - 10 : snow.halfY - 10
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

  // Only the DATA is rebuilt: the Repeater3D creates and destroys the
  // delegates with the model and they register themselves. Clearing
  // flakeNodes here would forget live delegates and hide the flakes.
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
    // The settled cap is the resting share of the pool, driving the sheet.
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

  // One flake: a billboarded quad with the six-arm sprite. The billboard
  // euler is ONE binding on the camera quaternion (all flakes read it); each
  // flake carries its own size from the state.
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
      source: snow.active ? Qt.resolvedUrl("../../../" + Snow.SPRITE) : ""
    }
    opacity: 0.95 * snow.fade
  }

  // Settled snow cap: fades in as flakes land, melts back when they stop.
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
