/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis flora: seeded clusters (atlantisFlora.js) of grass / bush /
// anemone / mushroom / rock anchors + the two principal corals + sparse
// static debris. Every piece RESTS its base exactly on the seabed plane
// (the holder centres bounds, so the node sits half its height above it);
// the 15 Hz sway rotates the PARENT node about that base pivot (the base
// never lifts), interpolated between updates by a Behavior. Group tints are
// shared per kind; the mirror copy is a geometric follower (no second sway
// simulation). Off-screen freezes the sway clock.

import QtQuick
import QtQuick3D

import "atlantisFlora.js" as Flora
import "atlantisSubstrate.js" as Substrate

// qmllint: solid is Cube and the loader items concrete holders at runtime;
// the declared Node/Item base types hide those members.
// qmllint disable missing-property

Node {
  id: atlantisFlora

  // The solid this flora decorates (read-only geometry source).
  required property Node solid

  // Flora switch (AtlantisFloraOn). Off = no nodes, no loaders, zero cost.
  property bool floraOn: false
  // Seed for deterministic clusters / sway phases.
  property int seed: 0
  // Mirror fade inputs (the original keeps 1 / false).
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  // Screen gate: hidden outputs run no sway clock.
  property bool screenVisible: true
  // Mirror follower: the leader flora block whose transforms are copied.
  property var followFlora: null
  readonly property bool following: followFlora !== null && followFlora !== undefined
  property int revision: 0
  property int leaderRevision: following ? followFlora.revision : -1
  onLeaderRevisionChanged: {
    if (atlantisFlora.floraOn && atlantisFlora.following) {
      atlantisFlora.syncFollowers();
    }
  }

  // Live pieces: scene nodes + holders + plan entries (base pivot at seabed).
  property var floraNodes: []
  property var floraModels: []
  property var plan: null
  property real swayClock: 0
  // Sway targets (15 Hz) and the smoothed angles applied at 30 Hz: the
  // interpolation between updates keeps the motion continuous without a
  // per-piece animation object.
  property var swayTarget: []
  property var swayNow: []
  readonly property real seabedY: -solid.faceSize.height / 2 + 2
  readonly property real inradius: solid.cylinderActive === true ? solid.cylinderRadius : solid.faceDistance
  readonly property real halfY: solid.faceSize.height / 2
  property int reliefSeed: 0
  // Local substrate height under a piece (static relief, sampled once).
  function groundY(x, z) {
    return atlantisFlora.seabedY + Substrate.heightAt(x, z, atlantisFlora.inradius, atlantisFlora.halfY, atlantisFlora.reliefSeed);
  }
  // Fake contact shadows: shared quad + material under flora groups.
  property var shadowNodes: []

  Component.onCompleted: {
    if (atlantisFlora.floraOn) {
      atlantisFlora.initFlora();
    }
  }
  onFloraOnChanged: {
    if (atlantisFlora.floraOn) {
      atlantisFlora.initFlora();
    } else {
      atlantisFlora.clearFlora();
    }
  }
  onSeedChanged: {
    if (atlantisFlora.floraOn && !atlantisFlora.following) {
      atlantisFlora.initFlora();
    }
  }
  onFollowFloraChanged: {
    if (atlantisFlora.floraOn) {
      atlantisFlora.initFlora();
    }
  }

  function initFlora() {
    atlantisFlora.clearFlora();
    if (atlantisFlora.following) {
      atlantisFlora.syncFollowers();
      return;
    }
    const inradius = atlantisFlora.solid.cylinderActive === true ? atlantisFlora.solid.cylinderRadius : atlantisFlora.solid.faceDistance;
    const h = atlantisFlora.solid.faceSize.height / 2;
    const plan = Flora.floraPlan(atlantisFlora.seed, inradius, h);
    atlantisFlora.plan = plan;
    const comp = Qt.createComponent(Qt.resolvedUrl("InteriorModel.qml"));
    if (comp.status !== Component.Ready) {
      console.warn("kube-effect: Atlantis flora model unavailable: " + comp.errorString());
      return;
    }
    const nodes = [];
    const models = [];
    for (let i = 0; i < plan.pieces.length; i++) {
      const piece = plan.pieces[i];
      const node = Qt.createQmlObject('import QtQuick3D; Node {}', atlantisFlora);
      node.parent = atlantisFlora;
      node.eulerRotation = Qt.vector3d(0, piece.az, 0);
      nodes.push(node);
      const item = comp.createObject(atlantisFlora, {
        sceneParent: node
      });
      item.modelFile = Qt.resolvedUrl("../" + piece.path);
      item.playback = false;
      item.mirrorCopy = atlantisFlora.mirrorCopy;
      item.mirrorStrength = Qt.binding(() => atlantisFlora.mirrorStrength);
      item.tintColor = plan.tints[piece.kind] === undefined ? "#ffffff" : plan.tints[piece.kind];
      item.swaySeed = piece.sway.ph * 1000 + i;
      item.swayAmp = piece.kind === "grass" ? piece.sway.amp : 0;
      item.swayFreq = piece.sway.freq;
      item.fitHeight = h * 2 * 0.35 * piece.scale;
      item.fitWidth = inradius * 0.55 * piece.scale;
      item.fitDepth = inradius * 0.55 * piece.scale;
      item.spinActive = false;
      // REST the base on the seabed (+ stack height); +0.5 px anti-z-fight
      // epsilon above the sand sheet (the sway pivots about this base).
      node.position = Qt.binding(() => Qt.vector3d(piece.x, atlantisFlora.groundY(piece.x, piece.z) + piece.y + 0.5 + (item.boundsValid ? item.yExtent / 2 : 0), piece.z));
      models.push(item);
    }
    atlantisFlora.floraNodes = nodes;
    atlantisFlora.floraModels = models;
    // Contact shadows under the first groups (never under fish).
    const shadowMat = Qt.createQmlObject('import QtQuick3D; PrincipledMaterial { lighting: PrincipledMaterial.NoLighting; alphaMode: PrincipledMaterial.Blend; cullMode: Material.NoCulling; opacity: 0.25 }', atlantisFlora);
    const shadowTex = Qt.createQmlObject('import QtQuick3D; Texture {}', atlantisFlora);
    shadowTex.source = Qt.resolvedUrl("../backgrounds/shadow-radial.png");
    shadowMat.baseColorMap = shadowTex;
    const shadows = [];
    const groups = {};
    for (const pc of plan.pieces) {
      if (pc.cluster >= 0 && groups[pc.cluster] === undefined) {
        groups[pc.cluster] = pc;
      }
    }
    const keys = Object.keys(groups).slice(0, 10);
    for (const k of keys) {
      const pc = groups[k];
      const sn = Qt.createQmlObject('import QtQuick3D; Node {}', atlantisFlora);
      sn.parent = atlantisFlora;
      sn.position = Qt.vector3d(pc.x, atlantisFlora.groundY(pc.x, pc.z) + 0.3, pc.z);
      sn.eulerRotation = Qt.vector3d(-90, 0, 0);
      const sm = Qt.createQmlObject('import QtQuick3D; Model { source: "#Rectangle"; pickable: false }', sn);
      const size = 70 + (parseInt(k, 10) % 3) * 30;
      sm.scale = Qt.vector3d(size / 100, size / 100, 1);
      sm.materials = [shadowMat];
      shadows.push(sn);
    }
    atlantisFlora.shadowNodes = shadows;
    atlantisFlora.revision++;
  }

  // Mirror follower: copies bound to the leader's live transforms.
  function syncFollowers() {
    atlantisFlora.clearFlora();
    const leader = atlantisFlora.followFlora;
    if (!leader) {
      return;
    }
    const comp = Qt.createComponent(Qt.resolvedUrl("InteriorModel.qml"));
    if (comp.status !== Component.Ready) {
      return;
    }
    const nodes = [];
    const models = [];
    for (let i = 0; i < leader.floraNodes.length; i++) {
      const src = leader.floraNodes[i];
      const srcModel = leader.floraModels[i];
      if (!src || !srcModel) {
        continue;
      }
      const node = Qt.createQmlObject('import QtQuick3D; Node {}', atlantisFlora);
      node.parent = atlantisFlora;
      node.position = Qt.binding(() => src.position);
      node.eulerRotation = Qt.binding(() => src.eulerRotation);
      node.scale = Qt.binding(() => src.scale);
      nodes.push(node);
      const item = comp.createObject(atlantisFlora, {
        sceneParent: node
      });
      item.modelFile = srcModel.modelFile;
      item.playback = false;
      item.mirrorCopy = true;
      item.mirrorStrength = Qt.binding(() => atlantisFlora.mirrorStrength);
      item.tintColor = srcModel.tintColor;
      item.fitHeight = Qt.binding(() => srcModel.fitHeight);
      item.fitWidth = Qt.binding(() => srcModel.fitWidth);
      item.fitDepth = Qt.binding(() => srcModel.fitDepth);
      item.spinActive = false;
      models.push(item);
    }
    atlantisFlora.floraNodes = nodes;
    atlantisFlora.floraModels = models;
    atlantisFlora.revision++;
  }

  // 15 Hz sway: parent-node rotation about the base pivot; rigid pieces
  // (rock / debris, amp 0) are skipped entirely (static after init).
  function tickSway(dt) {
    atlantisFlora.swayClock += dt;
    const t = atlantisFlora.swayClock;
    const plan = atlantisFlora.plan;
    if (plan === null) {
      return;
    }
    for (let i = 0; i < plan.pieces.length; i++) {
      const piece = plan.pieces[i];
      if (piece.sway.amp <= 0) {
        continue;
      }
      const node = atlantisFlora.floraNodes[i];
      if (!node) {
        continue;
      }
      const md = atlantisFlora.floraModels[i];
      if (piece.kind === "grass" && md && md.leafCount > 1) {
        // Multi-blade assets mece leaf by leaf inside the holder.
        md.setSwayTarget(t);
        continue;
      }
      // Single-node pieces: lean (small base rotation + lateral shift), not
      // a rigid fan spin about their own axis.
      const ax = piece.sway.amp * 0.6 * Math.sin(2 * Math.PI * piece.sway.freq * t + piece.sway.ph);
      const az = piece.sway.amp * 0.5 * Math.cos(2 * Math.PI * piece.sway.freq * 0.83 * t + piece.sway.ph2);
      atlantisFlora.swayTarget[i] = {
        x: ax * 180 / Math.PI,
        z: az * 180 / Math.PI,
        lx: Math.sin(2 * Math.PI * piece.sway.freq * t + piece.sway.ph) * 1.2,
        lz: Math.cos(2 * Math.PI * piece.sway.freq * 0.83 * t + piece.sway.ph2) * 1.2
      };
    }
  }

  // 30 Hz exponential smoothing toward the 15 Hz targets (base pivot fixed).
  function tickSmooth() {
    const plan = atlantisFlora.plan;
    if (plan === null) {
      return;
    }
    for (let i = 0; i < plan.pieces.length; i++) {
      const piece = plan.pieces[i];
      if (piece.sway.amp <= 0) {
        continue;
      }
      const node = atlantisFlora.floraNodes[i];
      const md0 = atlantisFlora.floraModels[i];
      const tgt = atlantisFlora.swayTarget[i];
      if (!node || tgt === undefined) {
        continue;
      }
      const now = atlantisFlora.swayNow[i] === undefined ? {
        x: 0,
        z: 0,
        lx: 0,
        lz: 0
      } : atlantisFlora.swayNow[i];
      now.x += (tgt.x - now.x) * 0.35;
      now.z += (tgt.z - now.z) * 0.35;
      now.lx += ((tgt.lx === undefined ? 0 : tgt.lx) - now.lx) * 0.35;
      now.lz += ((tgt.lz === undefined ? 0 : tgt.lz) - now.lz) * 0.35;
      atlantisFlora.swayNow[i] = now;
      node.eulerRotation = Qt.vector3d(now.x, piece.az, now.z);
      // Lean shift about the resting base position (the base stays planted).
      node.position = Qt.vector3d(piece.x + now.lx, atlantisFlora.groundY(piece.x, piece.z) + piece.y + 0.5 + (md0 && md0.boundsValid ? md0.yExtent / 2 : 0), piece.z + now.lz);
    }
    // Grass leaves smooth inside their holders (multi-blade assets only).
    for (let i = 0; i < plan.pieces.length; i++) {
      if (plan.pieces[i].kind === "grass") {
        const md = atlantisFlora.floraModels[i];
        if (md && md.leafCount > 1) {
          md.smoothSway();
        }
      }
    }
  }

  function clearFlora() {
    for (const model of atlantisFlora.floraModels) {
      if (model) {
        model.destroy();
      }
    }
    for (const node of atlantisFlora.floraNodes) {
      if (node) {
        node.destroy();
      }
    }
    for (const sn of atlantisFlora.shadowNodes) {
      if (sn) {
        sn.destroy();
      }
    }
    atlantisFlora.shadowNodes = [];
    atlantisFlora.floraNodes = [];
    atlantisFlora.floraModels = [];
    atlantisFlora.plan = null;
    atlantisFlora.swayTarget = [];
    atlantisFlora.swayNow = [];
    atlantisFlora.revision++;
  }
}
