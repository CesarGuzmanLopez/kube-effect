/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis bubbles: a fixed pool of camera-facing sprite quads (bubble-1.png)
// painted by one Repeater3D and one shared Texture; the physics is plain data
// in bubbleState, so the delegates are never rewritten.
//
// Each bubble rises to the surface and respawns at a fresh emission point
// (footprint corner or seeded interior point), reading the footprint every
// time, so a geometry change re-emits the pool. Nodes hang off this block so
// the floor mirror reflects them.

// qmllint: volume is the solid port; the pool delegates
// are generic Nodes. Silence per-site unknowns.
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/common/geometry/hullGeometry.js" as Hull
import "../../scene/cube"
import "../../domain/aquarium/atlantisBubbles.js" as Bubbles
import "../../domain/aquarium/atlantisVolume.js" as Volume
import "../../domain/aquarium/atlantisSwimWorld.js" as SwimWorld
import "../../domain/interior/globeGeometry.js" as GlobeGeo

Node {
  id: atlantisBubbles

  // The solid these bubbles rise in (read-only geometry source).
  required property VolumePort volume

  // Bubbles switch (AtlantisBubblesOn). Off = no nodes, zero cost.
  property bool bubblesOn: false
  // Seed for deterministic emission / stagger; a new seed re-rolls the pool.
  property int seed: 0
  // Water level 0..100 % of the interior height: bubbles rise to this surface.
  property real waterLevel: 80
  // Fish size knob: the sprite diameter is a small share of the fish budget.
  property int fishSize: 9

  // Rise state, one entry per bubble: { x, y, z, speed, phase, amp, delay }.
  property var bubbleState: []
  // Live bubble nodes indexed by pool slot: one per fixed pool slot while the
  // Repeater3D is active, so the length is the pool size, not how many bubbles
  // are rising (delay and visibility live in bubbleState).
  property var nodes: []
  // Fixed pool: the Repeater3D creates one delegate per slot and never more.
  readonly property int poolSize: 12
  // Sprite scale of the shared quad: the diameter follows the fish budget
  // (interior height x fish size), so the pool scales with the tank instead of
  // assuming a 100 px quad. A tank or fishSize change rescales it live through
  // this binding, no re-init.
  readonly property real spriteScale: Math.max(0.06, Math.min(0.25, Volume.budget(atlantisBubbles.halfY * 2, atlantisBubbles.fishSize) * 0.13 / 100))
  // Half-diagonal of the sprite quad (px): the containment margin.
  readonly property real halfDiag: atlantisBubbles.spriteScale * 100 * Math.SQRT2 / 2
  // Block-local LCG: emission draws never touch the swim placement sequence.
  property int lcg: 1
  // Live footprint identity: a count / shape / displacement change re-emits
  // the whole pool inside the new walls, never a stale mid-column rise.
  // Sphere-active only: a failed globe mesh keeps the flat solid sizing.
  readonly property bool sphere: volume.globeActive === true   // qmllint disable missing-property
  // Interior half height: the band edge on the sphere (the column ends with
  // the glass), the cap plane everywhere else.
  readonly property real halfY: atlantisBubbles.sphere ? GlobeGeo.globeBandHalfHeight(atlantisBubbles.volume.globeRadius, atlantisBubbles.volume.globeCapShare) : atlantisBubbles.volume.wallHalfHeight   // qmllint disable missing-property
  // Water surface of the column and the highest point a normal bubble
  // reaches: the globe footprint is clamped by the sphere at that ceiling, so
  // the top bubble stays inside the ball.
  readonly property real surfaceY: -atlantisBubbles.halfY + (atlantisBubbles.waterLevel / 100) * 2 * atlantisBubbles.halfY
  // Pool floor: the band floor on the globe (never -R, under the seabed).
  readonly property real bubbleStartY: Bubbles.poolStartY(atlantisBubbles.halfY, atlantisBubbles.sphere, atlantisBubbles.volume.globeRadius)   // qmllint disable missing-property
  readonly property real bubbleTopY: Bubbles.poolTopY(atlantisBubbles.bubbleStartY, atlantisBubbles.surfaceY)
  readonly property string footprintKey: volume.faceCount + "|" + (volume.cylinderActive === true) + "|" + (volume.starPointPanels === true) + "|" + sphere + "|" + volume.wallRadius.toFixed(1) + "|" + halfY.toFixed(1)   // qmllint disable missing-property
  onFootprintKeyChanged: {
    if (atlantisBubbles.bubblesOn) {
      for (const st of atlantisBubbles.bubbleState) {
        atlantisBubbles.respawn(st);
      }
    }
  }
  // Mirror fade: the mirror-copy material rides the floor strength (the
  // direct-view cutout stays fully opaque).
  property real mirrorStrength: 1
  // Mirror copy: the billboard normal is Y-flipped so the reflected sprite
  // still faces the camera through the (1,-1,1) flip.
  property bool mirrorCopy: false

  // One texture, two materials for the whole pool. Both decode only while the
  // bubbles are on (an inactive block never loads the PNG).
  Texture {
    id: bubbleTexture
    source: atlantisBubbles.bubblesOn ? Qt.resolvedUrl("../../../assets/aquarium/bubble-1.png") : ""
    minFilter: Texture.Linear
    magFilter: Texture.Linear
    mipFilter: Texture.Linear
    generateMipmaps: true
  }

  PrincipledMaterial {
    id: bubbleMaterial
    lighting: PrincipledMaterial.NoLighting
    // Mask, not Blend: Blend sprites sort by centre, so a surface bubble would
    // paint over the face; the cutout pass writes depth and faces occlude it.
    // Opacity stays 1: below it Qt re-sorts even a Mask material as translucent.
    alphaMode: PrincipledMaterial.Mask
    // The sprite is a soft blob: a 0.5 cutoff would leave a dot too small to
    // read; 0.18 keeps the body and stays a depth-writing cutout.
    alphaCutoff: 0.18
    cullMode: Material.NoCulling
    baseColorMap: bubbleTexture
    opacity: 1
  }

  // Mirror copy material: its OWN Blend instance over the same texture (a
  // shared object cannot fade per instance), alpha = the authored 0.9 times
  // the live floor strength.
  PrincipledMaterial {
    id: bubbleMirrorMaterial
    lighting: PrincipledMaterial.NoLighting
    alphaMode: PrincipledMaterial.Blend
    cullMode: Material.NoCulling
    baseColorMap: bubbleTexture
    opacity: 0.9 * atlantisBubbles.mirrorStrength
  }

  Repeater3D {
    model: atlantisBubbles.bubblesOn ? atlantisBubbles.poolSize : 0
    delegate: Node {
      id: bubbleRoot
      required property int index
      eulerRotation: atlantisBubbles.billboardEuler
      visible: false
      Model {
        source: "#Rectangle"
        pickable: false
        scale: Qt.vector3d(atlantisBubbles.spriteScale, atlantisBubbles.spriteScale, 1)
        materials: [atlantisBubbles.mirrorCopy ? bubbleMirrorMaterial : bubbleMaterial]
      }
      Component.onCompleted: atlantisBubbles.register(index, bubbleRoot)
      Component.onDestruction: atlantisBubbles.unregister(index, bubbleRoot)
    }
  }

  Component.onCompleted: {
    if (atlantisBubbles.bubblesOn) {
      atlantisBubbles.initBubbles();
    }
  }

  onBubblesOnChanged: {
    if (atlantisBubbles.bubblesOn) {
      atlantisBubbles.initBubbles();
    }
  }

  onSeedChanged: {
    if (atlantisBubbles.bubblesOn) {
      atlantisBubbles.initBubbles();
    }
  }

  // Billboard pose: the quad normal rides the camera quaternion; a round
  // sprite makes the in-plane spin irrelevant, so yaw/pitch suffice (mirror
  // Y-flip included). Delegates bind this value.
  readonly property vector3d billboardEuler: {
    if (!atlantisBubbles.bubblesOn) {
      return Qt.vector3d(0, 0, 0);
    }
    const n = atlantisBubbles.volume.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));   // qmllint disable missing-property
    const v = atlantisBubbles.mirrorCopy ? Qt.vector3d(n.x, -n.y, n.z) : n;
    const yaw = Math.atan2(v.x, v.z) * 180 / Math.PI;
    const pitch = -Math.asin(Math.max(-1, Math.min(1, v.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }

  // Node registry (Qt creates/destroys the delegates): indexed by pool slot,
  // guarded by identity and trimmed at the tail so length is the live count.
  function register(index, node) {
    const list = atlantisBubbles.nodes.slice();
    list[index] = node;
    atlantisBubbles.nodes = list;
  }

  function unregister(index, node) {
    if (atlantisBubbles.nodes[index] !== node) {
      return;
    }
    const list = atlantisBubbles.nodes.slice();
    list[index] = null;
    while (list.length > 0 && list[list.length - 1] === null) {
      list.pop();
    }
    atlantisBubbles.nodes = list;
  }

  function draw() {
    atlantisBubbles.lcg = (atlantisBubbles.lcg * 1103515245 + 12345) & 0x7fffffff;
    return atlantisBubbles.lcg / 0x80000000;
  }

  // Fresh footprint walls (read-only): drum radius or N-gon half-planes,
  // narrowed to the ball at the water surface.
  function footprintWalls() {
    return Bubbles.footprintWalls(atlantisBubbles.volume, atlantisBubbles.bubbleTopY);
  }

  // One emission point: a corner (inset off the wall) or a uniform interior
  // point, chosen anew on EVERY respawn.
  function emissionPoint() {
    return Bubbles.emissionPoint(atlantisBubbles.footprintWalls(), atlantisBubbles.draw, atlantisBubbles.halfDiag);
  }

  // Rebuild the whole pool state from the seed (data only; the nodes are the
  // delegates of the Repeater3D).
  function initBubbles() {
    atlantisBubbles.lcg = (atlantisBubbles.seed & 0x7fffffff) || 1;
    const states = [];
    for (let i = 0; i < atlantisBubbles.poolSize; i++) {
      const st = {
        x: 0,
        z: 0,
        y: atlantisBubbles.bubbleStartY,
        speed: 40,
        phase: 0,
        amp: 2,
        delay: i * 180 + atlantisBubbles.draw() * 400
      };
      atlantisBubbles.respawn(st);
      st.delay = i * 180 + atlantisBubbles.draw() * 400;
      states.push(st);
    }
    atlantisBubbles.bubbleState = states;
  }

  // Re-arm one bubble at a NEW emission point with a fresh staggered delay.
  function respawn(st) {
    return Bubbles.respawn(st, atlantisBubbles.bubbleStartY, atlantisBubbles.surfaceY, atlantisBubbles.footprintWalls(), atlantisBubbles.halfDiag, atlantisBubbles.draw);
  }

  // One clock for the whole pool: rise, wobble, respawn at the surface. The
  // aquarium's single clock calls this (Interior.tickAll); a missing/garbage
  // dt is ignored instead of poisoning every position with NaN.
  function tick(dt) {
    if (!Number.isFinite(dt) || dt <= 0) {
      return;
    }
    const topY = atlantisBubbles.bubbleTopY;
    // One walls object + margin per tick, not per bubble.
    const walls = atlantisBubbles.footprintWalls();
    const margin = atlantisBubbles.halfDiag + 2;
    const states = atlantisBubbles.bubbleState;
    for (let i = 0; i < states.length; i++) {
      const st = states[i];
      const node = atlantisBubbles.nodes[i];
      if (st.delay > 0) {
        st.delay -= dt * 1000;
        if (node) {
          node.visible = false;
        }
        continue;
      }
      st.y += st.speed * dt;
      // A splash jet owns a short ceiling above the surface; the normal pool
      // stops at the water surface.
      const top = SwimWorld.bubbleTop(st, topY);
      if (st.y >= top) {
        atlantisBubbles.respawn(st);
        if (node) {
          node.visible = false;
        }
        continue;
      }
      st.phase += dt * 2;
      // Wobble included, then clamp: the whole quad stays inside the walls.
      const c = Hull.clampToWalls(st.x + Math.sin(st.phase) * st.amp, st.z + Math.cos(st.phase * 0.7) * st.amp * 0.6, walls, margin);
      if (node) {
        node.visible = true;
        node.position = Qt.vector3d(c.x, st.y, c.z);
      }
    }
  }

  // Panic burst (fast cube spin): relaunch up to n idle bubbles from the sand,
  // faster and together. The fixed pool is reused (never past poolSize); data
  // only, the next tick moves the nodes.
  function burst(n) {
    const want = Math.max(0, Math.min(atlantisBubbles.poolSize, Math.floor(Number(n) || 0)));
    const picks = SwimWorld.splashPick(atlantisBubbles.bubbleState, want);
    const column = Math.max(20, atlantisBubbles.surfaceY - 2 - atlantisBubbles.bubbleStartY);
    for (let p = 0; p < picks.length; p++) {
      const st = atlantisBubbles.bubbleState[picks[p]];
      const e = atlantisBubbles.emissionPoint();
      st.x = e.x;
      st.z = e.z;
      st.y = atlantisBubbles.bubbleStartY;
      // Faster rise and a short stagger: the jet leaves together.
      st.speed = column / (1.1 + 0.4 * atlantisBubbles.draw());
      st.phase = atlantisBubbles.draw() * 2 * Math.PI;
      st.amp = 1 + atlantisBubbles.draw() * 2;
      st.delay = atlantisBubbles.draw() * 120;
      // Sand launch, not a surface jet.
      st.jet = false;
      st.top = 0;
    }
  }

  // Breach splash: reuse up to n idle (delayed) pool bubbles as a short jet
  // at the crossing point; they rise briefly and respawn normally. Data only:
  // the next tick moves their nodes.
  function splash(x, z, surfaceY, n) {
    const picks = SwimWorld.splashPick(atlantisBubbles.bubbleState, n);
    for (const i of picks) {
      const st = atlantisBubbles.bubbleState[i];
      st.x = x + (atlantisBubbles.draw() - 0.5) * 8;
      st.z = z + (atlantisBubbles.draw() - 0.5) * 8;
      st.y = surfaceY - 2;
      // Jet: its own top above the surface (bubbleTop) and a rise slower than
      // the pool, so the splash reads for a moment instead of respawning on
      // the very next tick.
      st.jet = true;
      st.top = surfaceY + 20;
      st.speed = 12 + atlantisBubbles.draw() * 8;
      st.amp = 1;
      st.delay = 0;
    }
  }
}
