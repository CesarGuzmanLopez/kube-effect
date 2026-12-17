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

  // Interior geometry, owned by ChristmasScene: the equatorial band on the
  // ball, the cap plane on every other solid (one computation for the globe).
  required property bool sphere
  required property real halfY
  required property real floorY
  // Horizontal extent: the tank footprint on the ball, the interior wall
  // elsewhere. Not the scene's band radius: the tank disc is inset a hair.
  readonly property real inradius: snow.sphere ? snow.volume.tankShape.radius : snow.volume.wallRadius
  // Snow rests a hair above the floor plane; the column tops out under the
  // band edge on the ball (the band is symmetric about the equator) and under
  // the cap elsewhere.
  readonly property real snowFloorY: snow.floorY + 6
  readonly property real topY: snow.sphere ? -snow.floorY - 10 : snow.halfY - 10
  readonly property int flakeCount: Lod.snowCountFor(Snow.flakeCount(snow.density), snow.volume.faceSize.width, snow.volume.faceSize.height, snow.lowQuality)

  // Flake data (plain numbers) and the live nodes.
  property var flakeState: []
  property var flakeNodes: []
  property var draw: null
  // Settled cap, 0..1: grows with landing flakes, melts slowly.
  property real settled: 0
  // The cap is a square: its corners sit at side/sqrt(2) from the middle, so
  // the side stops at sqrt(2) times the tank radius and never pierces the
  // glass (cheap bound; the glass at the band floor is a hair wider).
  readonly property real capSide: Math.SQRT2 * snow.inradius
  // Mirror fade: the reflection is a faint copy, not a second opaque globe.
  property real mirrorStrength: 1
  readonly property real fade: Math.max(0, Math.min(1, snow.mirrorStrength))

  onActiveChanged: snow.rebuild()
  onSeedChanged: snow.rebuild()
  // flakeCount already folds density, LowQuality and the face size.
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
    snow.flakeState = Snow.makeState(snow.seed, snow.flakeCount, snow.inradius, snow.topY, snow.snowFloorY);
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
    const r = Snow.step(state, dt, snow.disturbance, snow.inradius, snow.topY, snow.snowFloorY, snow.draw);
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
    position: Qt.vector3d(0, snow.snowFloorY + 1 + 8 * snow.settled, 0)
    scale: Qt.vector3d(snow.capSide / 100, snow.capSide / 100, 1)
    pickable: false
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      baseColor: "#eef4ff"
      alphaMode: PrincipledMaterial.Blend
      opacity: 0.75 * snow.settled * snow.fade
    }
  }
}
