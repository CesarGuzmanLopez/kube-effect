/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis bubbles: a FIXED pool of camera-facing sprite quads (bubble-1.png,
// alpha PNG) reused forever. Qt owns the pool: one Repeater3D over the pool
// size creates one Node per bubble, and one shared Texture + PrincipledMaterial
// paint them. The physics is plain data in bubbleState (no QML object
// references), so initBubbles/respawn/tick only compute numbers and the
// delegates stay untouched.
//
// Each bubble waits a staggered delay, rises from the seabed to the water
// surface and respawns at a NEW emission point: the footprint corners (N-gon
// vertices / drum rim) half the time, a seeded uniform-area interior point the
// rest. Geometry is read FRESH from the solid on every respawn (desktop count
// and shape change the footprint live). Nodes hang off THIS block so the floor
// mirror reflects them under its flip. Only paints when bubblesOn is true.
//
// Two special launches share the pool. The breach splash sets `jet` with its
// own short `top` above the surface, so it lingers instead of respawning on
// the next tick; the panic burst relaunches idle bubbles from the sand like a
// normal rise, only faster and together (never a jet).

// qmllint: solid is Cube at runtime but declared as Node; the pool delegates
// are generic Nodes. Silence per-site unknowns.
// qmllint disable missing-property

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "atlantisGeometry.js" as Geometry
import "atlantisSwim.js" as GeometrySplash

Node {
  id: atlantisBubbles

  // The solid these bubbles rise in (read-only geometry source).
  required property Node solid

  // Bubbles switch (AtlantisBubblesOn). Off = no nodes, zero cost.
  property bool bubblesOn: false
  // Seed for deterministic emission / stagger; a new seed re-rolls the pool.
  property int seed: 0
  // Water level 0..100 % of the interior height: bubbles rise to this surface.
  property real waterLevel: 60
  // Fish size knob: the sprite diameter stays proportional to the budget.
  property int fishSize: 14

  // Rise state, one entry per bubble: { x, y, z, speed, phase, amp, delay }.
  property var bubbleState: []
  // Live bubble nodes by pool index (the Aquarium registration pattern).
  property var nodes: []
  readonly property int poolSize: 12
  // Sprite scale of the shared quad: a fishSize change rescales the pool live
  // through this binding (no re-init).
  readonly property real spriteScale: Math.max(0.06, Math.min(0.25, atlantisBubbles.fishSize / 100 * 1.15))
  // Half-diagonal of the sprite quad (px): the containment margin.
  readonly property real halfDiag: atlantisBubbles.spriteScale * 100 * Math.SQRT2 / 2
  // Block-local LCG: emission draws never touch the swim placement sequence.
  property int lcg: 1
  // Live footprint identity: a desktop-count / shape / displacement change
  // re-emits the whole pool inside the NEW walls (no stale mid-column rise).
  readonly property string footprintKey: solid.faceCount + "|" + (solid.cylinderActive === true) + "|" + solid.faceDistance.toFixed(1) + "|" + solid.cylinderRadius.toFixed(1)   // qmllint disable missing-property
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
    source: atlantisBubbles.bubblesOn ? Qt.resolvedUrl("../examples/bubble-1.png") : ""
  }

  PrincipledMaterial {
    id: bubbleMaterial
    lighting: PrincipledMaterial.NoLighting
    // MASK, not Blend, for the real bubbles: a Blend sprite is sorted by its
    // CENTRE, and a bubble near the water surface sits closer to the camera
    // than a face's centre, so Qt draws it AFTER the face and it appears
    // painted over the cube. The cutout pass writes depth and is drawn before
    // the faces, which occlude it. opacity stays 1: Qt treats any opacity < 1
    // as translucent EVEN under Mask, which would rejoin the sorted Blend pass
    // and lose the depth-writing cutout.
    alphaMode: PrincipledMaterial.Mask
    // The sprite is a soft blob (12 % of the texture is above 0.5 alpha): a
    // 0.5 cutoff left a dot so small the bubbles read as gone. 0.18 keeps the
    // body of the sprite and stays a cutout (depth write, faces occlude it).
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

  // Billboard pose: the quad normal rides the camera quaternion (the image
  // Billboard pattern); a round sprite makes the in-plane spin irrelevant,
  // so euler yaw/pitch from the normal is enough (and mirror-compensable).
  // Computed ONCE per camera/mirror change: this readonly binding is the one
  // evaluation, and every delegate below binds this value instead of
  // re-deriving the euler per bubble on every camera step.
  readonly property vector3d billboardEuler: {
    const n = atlantisBubbles.solid.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));   // qmllint disable missing-property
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

  // Fresh footprint walls (read-only): drum radius or N-gon half-planes.
  function footprintWalls() {
    const s = atlantisBubbles.solid;
    const cyl = s.cylinderActive === true;   // qmllint disable missing-property
    const radius = s.cylinderRadius;   // qmllint disable missing-property
    const az0 = s.faceAzimuth(0);   // qmllint disable missing-property
    const sides = s.geometryCount;   // qmllint disable missing-property
    const apothem = s.faceDistance;   // qmllint disable missing-property
    return cyl ? {
      cylinder: true,
      radius: radius,
      azimuth0: az0
    } : {
      sides: sides,
      apothem: apothem,
      azimuth0: az0
    };
  }

  // One emission point: a corner (inset off the wall) or a uniform interior
  // point, chosen anew on EVERY respawn.
  function emissionPoint() {
    const walls = atlantisBubbles.footprintWalls();
    const d = atlantisBubbles.draw;
    if (d() < 0.5) {
      const corners = Geometry.polygonCorners(walls.sides, walls.apothem, walls.radius, walls.cylinder === true, walls.azimuth0);
      if (corners.length > 0) {
        const c = corners[Math.floor(d() * corners.length) % corners.length];
        // Well inside the corner: the quad centred here stays off the faces.
        const inset = 0.62 + 0.08 * d();
        return {
          x: c.x * inset,
          z: c.z * inset
        };
      }
    }
    return Geometry.samplePoint(walls, d, atlantisBubbles.halfDiag + 4);
  }

  // Rebuild the whole pool state from the seed (data only; the nodes are the
  // delegates of the Repeater3D).
  function initBubbles() {
    atlantisBubbles.lcg = (atlantisBubbles.seed & 0x7fffffff) || 1;
    const h = atlantisBubbles.solid.faceSize.height / 2;   // qmllint disable missing-property
    const states = [];
    for (let i = 0; i < atlantisBubbles.poolSize; i++) {
      const st = {
        x: 0,
        z: 0,
        y: -h + 4,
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
    const h = atlantisBubbles.solid.faceSize.height / 2;   // qmllint disable missing-property
    const surfaceY = -h + (atlantisBubbles.waterLevel / 100) * 2 * h;
    const column = Math.max(20, surfaceY - 2 - (-h + 4));
    const p = atlantisBubbles.emissionPoint();
    st.x = p.x;
    st.z = p.z;
    st.y = -h + 4;
    st.speed = column / (3 + atlantisBubbles.draw() * 3);
    st.phase = atlantisBubbles.draw() * 2 * Math.PI;
    st.amp = 2 + atlantisBubbles.draw() * 3;
    st.delay = 400 + atlantisBubbles.draw() * 2200;
    // A respawn is a normal rise again: no jet ceiling survives it.
    st.jet = false;
    st.top = 0;
    const c0 = Geometry.clampToWalls(st.x, st.z, atlantisBubbles.footprintWalls(), atlantisBubbles.halfDiag + 2);
    st.x = c0.x;
    st.z = c0.z;
  }

  // One clock for the whole pool: rise, wobble, respawn at the surface. The
  // aquarium's single clock calls this (Interior.tickAll); a missing/garbage
  // dt is ignored instead of poisoning every position with NaN.
  function tick(dt) {
    if (!Number.isFinite(dt) || dt <= 0) {
      return;
    }
    const h = atlantisBubbles.solid.faceSize.height / 2;   // qmllint disable missing-property
    const surfaceY = -h + (atlantisBubbles.waterLevel / 100) * 2 * h;
    const topY = Math.max(-h + 8, surfaceY - 2);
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
      const top = GeometrySplash.bubbleTop(st, topY);
      if (st.y >= top) {
        atlantisBubbles.respawn(st);
        if (node) {
          node.visible = false;
        }
        continue;
      }
      st.phase += dt * 2;
      // Wobble included, then clamp: the whole quad stays inside the walls.
      const c = Geometry.clampToWalls(st.x + Math.sin(st.phase) * st.amp, st.z + Math.cos(st.phase * 0.7) * st.amp * 0.6, walls, margin);
      if (node) {
        node.visible = true;
        node.position = Qt.vector3d(c.x, st.y, c.z);
      }
    }
  }

  // Panic burst (fast cube spin): relaunch up to n idle bubbles from the
  // SAND with a short delay and a faster rise. It reuses the FIXED pool (the
  // splash picker), so a burst never creates nodes and never exceeds the pool
  // size: n above the idle count simply launches every idle bubble. Data
  // only: the next tick moves their nodes.
  function burst(n) {
    const want = Math.max(0, Math.min(atlantisBubbles.poolSize, Math.floor(Number(n) || 0)));
    const picks = GeometrySplash.splashPick(atlantisBubbles.bubbleState, want);
    const h = atlantisBubbles.solid.faceSize.height / 2;   // qmllint disable missing-property
    const surfaceY = -h + (atlantisBubbles.waterLevel / 100) * 2 * h;
    const column = Math.max(20, surfaceY - 2 - (-h + 4));
    for (let p = 0; p < picks.length; p++) {
      const st = atlantisBubbles.bubbleState[picks[p]];
      const e = atlantisBubbles.emissionPoint();
      st.x = e.x;
      st.z = e.z;
      st.y = -h + 4;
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
    const picks = GeometrySplash.splashPick(atlantisBubbles.bubbleState, n);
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
