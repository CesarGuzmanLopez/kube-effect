/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis bubbles: a FIXED pool of camera-facing sprite quads (bubble-1.png,
// alpha PNG) reused forever (no create/destroy per cycle), one shared
// material + texture, one 50 ms clock. Each
// bubble waits a staggered delay, rises from the seabed to the water surface
// and respawns at a NEW emission point: the footprint corners (N-gon vertices
// / drum rim) half the time, a seeded uniform-area interior point the rest.
// Geometry is read FRESH from the solid on every respawn (desktop count and
// shape change the footprint live). Nodes hang off THIS block so the floor
// mirror reflects them under its flip. Only paints when bubblesOn is true.

import QtQuick
import QtQuick3D

import "atlantisGeometry.js" as Geometry
import "atlantisSwim.js" as GeometrySplash

// qmllint: solid is Cube at runtime but declared as Node; the pool nodes are
// created via createQmlObject (generic QObject). Silence per-site unknowns.
// qmllint disable missing-property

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
  // Fish size knob: bubble diameter stays proportional to the fish budget.
  property int fishSize: 14

  // Fixed pool: scene nodes (one per bubble) and their rise state.
  property var bubbleNodes: []
  property var bubbleState: []
  // Models + the shared material, destroyed together on deactivate.
  property var poolResources: []
  readonly property int poolSize: 12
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
  // Mirror fade: the shared material rides the floor strength.
  property real mirrorStrength: 1
  // Mirror copy: the billboard normal is Y-flipped so the reflected sprite
  // still faces the camera through the (1,-1,1) flip.
  property bool mirrorCopy: false
  // Half-diagonal of the sprite quad (px): the containment margin.
  property real halfDiag: 12
  property var poolMaterial: null
  onMirrorStrengthChanged: {
    if (atlantisBubbles.poolMaterial) {
      atlantisBubbles.poolMaterial.opacity = 0.9 * atlantisBubbles.mirrorStrength;   // qmllint disable missing-property
    }
  }

  // Billboard pose: the quad normal rides the camera quaternion (the image
  // Billboard pattern); a round sprite makes the in-plane spin irrelevant,
  // so euler yaw/pitch from the normal is enough (and mirror-compensable).
  function billboardEuler() {
    const n = atlantisBubbles.solid.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));   // qmllint disable missing-property
    const v = atlantisBubbles.mirrorCopy ? Qt.vector3d(n.x, -n.y, n.z) : n;
    const yaw = Math.atan2(v.x, v.z) * 180 / Math.PI;
    const pitch = -Math.asin(Math.max(-1, Math.min(1, v.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }

  Component.onCompleted: {
    if (atlantisBubbles.bubblesOn) {
      atlantisBubbles.initBubbles();
    }
  }

  onBubblesOnChanged: {
    if (atlantisBubbles.bubblesOn) {
      atlantisBubbles.initBubbles();
    } else {
      atlantisBubbles.clearBubbles();
    }
  }

  onSeedChanged: {
    if (atlantisBubbles.bubblesOn) {
      atlantisBubbles.initBubbles();
    }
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

  function initBubbles() {
    atlantisBubbles.clearBubbles();
    atlantisBubbles.lcg = (atlantisBubbles.seed & 0x7fffffff) || 1;
    const h = atlantisBubbles.solid.faceSize.height / 2;   // qmllint disable missing-property
    const bottomY = -h + 4;
    // Bounded billboard: diameter <= 25 px, and the containment margin below
    // covers its half-diagonal so no corner of the quad leaves the silhouette.
    const sc = Math.max(0.06, Math.min(0.25, atlantisBubbles.fishSize / 100 * 1.15));
    atlantisBubbles.halfDiag = sc * 100 * Math.SQRT2 / 2;
    const tex = Qt.createQmlObject('import QtQuick3D; Texture {}', atlantisBubbles);
    tex.source = Qt.resolvedUrl("../examples/bubble-1.png");   // qmllint disable missing-property
    atlantisBubbles.poolResources.push(tex);
    const mat = Qt.createQmlObject('import QtQuick3D; PrincipledMaterial { lighting: PrincipledMaterial.NoLighting; alphaMode: PrincipledMaterial.Blend; cullMode: Material.NoCulling }', atlantisBubbles);
    mat.baseColorMap = tex;   // qmllint disable missing-property
    mat.opacity = 0.9 * atlantisBubbles.mirrorStrength;   // qmllint disable missing-property
    atlantisBubbles.poolMaterial = mat;
    atlantisBubbles.poolResources.push(mat);
    for (let i = 0; i < atlantisBubbles.poolSize; i++) {
      const node = Qt.createQmlObject('import QtQuick3D; Node {}', atlantisBubbles);
      node.parent = atlantisBubbles;   // qmllint disable missing-property
      node.eulerRotation = Qt.binding(() => atlantisBubbles.billboardEuler());   // qmllint disable missing-property
      const bubble = Qt.createQmlObject('import QtQuick3D; Model { source: "#Rectangle"; pickable: false }', node);
      bubble.scale = Qt.vector3d(sc, sc, 1);   // qmllint disable missing-property
      bubble.materials = [mat];   // qmllint disable missing-property
      atlantisBubbles.poolResources.push(bubble);
      atlantisBubbles.bubbleNodes.push(node);
      const st = {
        node: node,
        x: 0,
        z: 0,
        y: bottomY,
        speed: 40,
        phase: 0,
        amp: 2,
        delay: i * 180 + atlantisBubbles.draw() * 400
      };
      atlantisBubbles.respawn(st);
      st.delay = i * 180 + atlantisBubbles.draw() * 400;
      atlantisBubbles.bubbleState.push(st);
    }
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
    const c0 = Geometry.clampToWalls(st.x, st.z, atlantisBubbles.footprintWalls(), atlantisBubbles.halfDiag + 2);
    st.x = c0.x;
    st.z = c0.z;
    st.node.visible = false;   // qmllint disable missing-property
    st.node.position = Qt.vector3d(st.x, st.y, st.z);   // qmllint disable missing-property
  }

  // One clock for the whole pool: rise, wobble, respawn at the surface.
  function tick(dt) {
    const h = atlantisBubbles.solid.faceSize.height / 2;   // qmllint disable missing-property
    const surfaceY = -h + (atlantisBubbles.waterLevel / 100) * 2 * h;
    const topY = Math.max(-h + 8, surfaceY - 2);
    // One walls object + margin per tick, not per bubble.
    const walls = atlantisBubbles.footprintWalls();
    const margin = atlantisBubbles.halfDiag + 2;
    for (const st of atlantisBubbles.bubbleState) {
      if (st.delay > 0) {
        st.delay -= dt * 1000;
        continue;
      }
      st.y += st.speed * dt;
      if (st.y >= topY) {
        atlantisBubbles.respawn(st);
        continue;
      }
      st.phase += dt * 2;
      // Wobble included, then clamp: the whole quad stays inside the walls.
      const c = Geometry.clampToWalls(st.x + Math.sin(st.phase) * st.amp, st.z + Math.cos(st.phase * 0.7) * st.amp * 0.6, walls, margin);
      st.node.visible = true;   // qmllint disable missing-property
      st.node.position = Qt.vector3d(c.x, st.y, c.z);   // qmllint disable missing-property
    }
  }

  // Breach splash: reuse up to n idle (delayed) pool bubbles as a short jet
  // at the crossing point; they rise briefly and respawn normally. No nodes
  // are created or destroyed.
  function splash(x, z, surfaceY, n) {
    const picks = GeometrySplash.splashPick(atlantisBubbles.bubbleState, n);
    for (const i of picks) {
      const st = atlantisBubbles.bubbleState[i];
      st.x = x + (atlantisBubbles.draw() - 0.5) * 8;
      st.z = z + (atlantisBubbles.draw() - 0.5) * 8;
      st.y = surfaceY - 2;
      st.speed = 50 + atlantisBubbles.draw() * 30;
      st.amp = 1;
      st.delay = 0;
      st.node.visible = true;   // qmllint disable missing-property
      st.node.position = Qt.vector3d(st.x, st.y, st.z);   // qmllint disable missing-property
    }
  }

  function clearBubbles() {
    for (const node of atlantisBubbles.bubbleNodes) {
      if (node) {
        node.destroy();
      }
    }
    for (const res of atlantisBubbles.poolResources) {
      if (res) {
        res.destroy();
      }
    }
    atlantisBubbles.bubbleNodes = [];
    atlantisBubbles.bubbleState = [];
    atlantisBubbles.poolResources = [];
    atlantisBubbles.poolMaterial = null;
  }

  Timer {
    id: bubbleTimer
    interval: 50
    repeat: true
    running: atlantisBubbles.bubblesOn
    onTriggered: atlantisBubbles.tick()
  }
}
