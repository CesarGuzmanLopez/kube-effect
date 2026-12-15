/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// glTF clip pairing, rest-pose tracking and frame playback behind
// InteriorModel.qml. The loaded subtree arrives as rootNode; the holder owns
// the RuntimeLoader (AssetUtils) and the CLI/state wiring.

import QtQuick
import QtQuick3D

import "../../domain/interior/gltfAnimation.js" as Gltf

// qmllint: rootNode is a runtime model tree and its nodes resolve dynamically.
// qmllint disable missing-property

QtObject {
  id: anim

  property var rootNode: null
  property var parsed: null
  property bool playing: true
  property int clip: 0
  property string clipName: ""
  property real motionGain: 1
  property real phaseOffset: 0
  property url modelFile: ""

  // --- Parse state: pairs and scratch (per rebuild) ---
  property var pairs: []
  // Reused slerp buffer: one holder scratch, refilled per sampled frame.
  property var slerpScratch: []
  property real duration: 0
  property real clock: 0
  // Rest TRS of every animated node (per file load): a clip switch restores
  // the nodes the new clip does not cover, so "static pose" means the
  // authored pose, never a frozen last frame.
  property var restPoses: null
  // Resolved swimming clip index (-1 = none / static), for diagnostics.
  property int clipResolved: -1
  property bool clipWarned: false
  readonly property int pairCount: anim.pairs.length

  // Lazy rest map: Object.create lives in a function, not a property
  // initializer: KWin re-evaluates bindings during teardown, when the
  // engine globals are gone (TypeError). Calls run only from live paths.
  function restMap() {
    if (anim.restPoses === null) {
      // Null-prototype map: a node named "constructor"/"toString" must not
      // collide with Object.prototype; the typeof guard covers teardown-time
      // calls, when a plain literal is enough.
      anim.restPoses = typeof Object !== "undefined" ? Object.create(null) : {};
    }
    return anim.restPoses;
  }

  function resetRestPoses() {
    anim.restPoses = Object.create(null);
  }

  // (Re)build the active clip from the CACHED parse: channels map onto
  // loaded nodes by objectName, unmapped ones drop (no pairs = Timer off).
  // Every early return restores the authored rest pose, never a frozen one.
  function rebuild() {
    // On a clip switch the pose must not snap to rest: only the nodes the
    // new clip drops get their rest pose back.
    anim.pairs = [];
    anim.duration = 0;
    anim.clock = 0;
    if (!anim.playing || anim.parsed === null || Gltf.clipCount(anim.parsed) === 0) {
      anim.restoreDropped([]);
      return;
    }
    // Name-first with a safe chain; index 0 is NEVER a blind fallback (it
    // can be Attack/Death). No swimming clip -> static pose + one warn.
    const named = anim.clipName.length > 0 ? Gltf.resolveSwimClip(anim.parsed, anim.clipName, ["Swimming_Fast", "Swimming_Impulse"]) : anim.clip;
    if (anim.clipName.length > 0 && named < 0) {
      // Defer the warn one event-loop turn: a reused holder can pair the
      // new clip name with the previous file's parse (binding order is
      // undefined); re-check the settled state before complaining.
      const wanted = anim.clipName;
      const file = String(anim.modelFile);
      Qt.callLater(function () {
        if (String(anim.modelFile) !== file || anim.clipName !== wanted) {
          return;
        }
        if (anim.parsed !== null && Gltf.resolveSwimClip(anim.parsed, wanted, ["Swimming_Fast", "Swimming_Impulse"]) >= 0) {
          return;
        }
        if (!anim.clipWarned) {
          anim.clipWarned = true;
          console.warn("kube-effect: " + anim.modelFile + " carries no Swimming clip; the model stays static");
        }
      });
      // Static pose contract: an unresolvable name restores the authored
      // pose instead of leaving the previous clip's last frame stuck.
      anim.restoreDropped([]);
      return;
    }
    anim.clipResolved = named;
    const clipData = Gltf.buildClip(anim.parsed, named < 0 ? 0 : named);
    if (clipData === null) {
      anim.restoreDropped([]);
      return;
    }
    // Null-prototype map: a glTF node named "constructor"/"toString" must
    // not pair with an inherited Object.prototype member.
    const nodes = Object.create(null);
    const nameCount = Object.create(null);
    anim.indexNodes(anim.rootNode, nodes, nameCount);
    // Top-level glTF node names: their translation channels are root motion
    // (the clip would advance the fish and snap on loop) -> ignored here.
    const rootNames = [];
    if (anim.rootNode !== null && anim.rootNode !== undefined && anim.rootNode.children !== undefined) {
      for (const ch of anim.rootNode.children) {
        if (ch && ch.objectName !== undefined && ch.objectName.length > 0) {
          rootNames.push(ch.objectName);
        }
      }
    }
    const pairs = [];
    for (const channel of clipData.channels) {
      // Root translation is ignored: Boids owns the position.
      if (Gltf.isRootTranslation(channel.path, channel.name, rootNames)) {
        continue;
      }
      // Name-first mapping onto the loaded node. A duplicated glTF name
      // cannot be resolved safely, so it drops (counted, never misapplied).
      const node = nodes[channel.name];
      if (nameCount[channel.name] > 1) {
        continue;
      }
      if (node !== undefined) {
        pairs.push({
          channel: channel,
          node: node,
          // Reusable sample buffer: one array per channel, filled every
          // frame instead of allocating a fresh one (GC churn at 60 fps).
          out: []
        });
      }
    }
    if (pairs.length === 0) {
      anim.restoreDropped([]);
      return;
    }
    // Snapshot the rest TRS BEFORE the first frame writes it; bones the
    // previous clip already animated keep their recorded rest entry, and
    // restoreDropped below drops the ones the new clip does not cover.
    const rest = anim.restMap();
    for (const pair of pairs) {
      const restKey = pair.channel.name + "|" + pair.channel.path;
      if (rest[restKey] === undefined) {
        rest[restKey] = {
          node: pair.node,
          position: pair.node.position,
          rotation: pair.node.rotation,
          scale: pair.node.scale
        };
      }
    }
    anim.restoreDropped(pairs);
    anim.pairs = pairs;
    anim.duration = clipData.duration;
    const phase = Number.isFinite(anim.phaseOffset) ? Math.min(0.99, Math.max(0, anim.phaseOffset)) : 0;
    anim.clock = phase * anim.duration;
    anim.applyFrame(anim.clock);
  }

  // Rest pose for the bones the PREVIOUS clip animated and the new one does
  // not (a dropped bone must not keep the old clip's transform). Nodes still
  // animated are left alone, so switching clips never snaps the whole fish.
  function restoreDropped(newPairs) {
    const keep = Object.create(null);
    for (const p of newPairs) {
      keep[p.channel.name + "|" + p.channel.path] = true;
    }
    const rest = anim.restMap();
    for (const name in rest) {
      if (keep[name] === true) {
        continue;
      }
      const entry = rest[name];
      if (entry.node) {
        entry.node.position = entry.position;
        entry.node.rotation = entry.rotation;
        entry.node.scale = entry.scale;
      }
      delete rest[name];
    }
  }

  function stopPlayback() {
    // Clear the playback state FIRST: the animTimer binding stops on the
    // empty pairs, so no tick can write a joint mid-restoration.
    anim.pairs = [];
    anim.duration = 0;
    anim.clock = 0;
    const rest = anim.restMap();
    for (const name in rest) {
      const entry = rest[name];
      // A destroyed node (loader reload) leaves a dangling entry: skip it.
      if (entry.node) {
        entry.node.position = entry.position;
        entry.node.rotation = entry.rotation;
        entry.node.scale = entry.scale;
      }
    }
  }

  // Walk the loaded subtree: children AND resources (either can be
  // undefined on non-Node QObjects). Only Nodes carry joint names.
  function indexNodes(object, map, nameCount) {
    if (object === null || object === undefined) {
      return;
    }
    if (object instanceof Node && object.objectName.length > 0) {
      map[object.objectName] = object;
      if (nameCount !== undefined) {
        nameCount[object.objectName] = (nameCount[object.objectName] || 0) + 1;
      }
    }
    if (object.children !== undefined) {
      for (let i = 0; i < object.children.length; ++i) {
        anim.indexNodes(object.children[i], map, nameCount);
      }
    }
    if (object.resources !== undefined) {
      for (let j = 0; j < object.resources.length; ++j) {
        anim.indexNodes(object.resources[j], map, nameCount);
      }
    }
  }

  // One frame: glTF [x,y,z,w] -> Qt.quaternion(w,x,y,z); translation/scale
  // -> vector3d. Writing the joints deforms the skinned mesh (the Skin's
  // joints ARE these nodes; motionGain slerps them toward rest).
  function applyFrame(t) {
    const gain = Math.min(1, Math.max(0, Number.isFinite(anim.motionGain) ? anim.motionGain : 1));
    const restPoses = anim.restMap();
    // The sample record is a debug trace only: no per-frame copy while
    // the HUD stays off.
    for (const pair of anim.pairs) {
      const v = Gltf.sampleChannel(pair.channel, t, pair.out);
      if (v === null) {
        continue;
      }
      if (pair.channel.path === "rotation") {
        let qx = v[0];
        let qy = v[1];
        let qz = v[2];
        let qw = v[3];
        if (gain < 1) {
          const rest = restPoses[pair.channel.name + "|" + pair.channel.path];
          const rq = rest !== undefined ? rest.rotation : Qt.quaternion(1, 0, 0, 0);
          const blended = Gltf.slerp([rq.x, rq.y, rq.z, rq.scalar], [qx, qy, qz, qw], gain, anim.slerpScratch);
          qx = blended[0];
          qy = blended[1];
          qz = blended[2];
          qw = blended[3];
        }
        pair.node.rotation = Qt.quaternion(qw, qx, qy, qz);
      } else if (pair.channel.path === "translation") {
        pair.node.position = Qt.vector3d(v[0], v[1], v[2]);
      } else if (pair.channel.path === "scale") {
        pair.node.scale = Qt.vector3d(v[0], v[1], v[2]);
      }
    }
  }

  function tick(dt) {
    if (!(anim.duration > 0)) {
      return;
    }
    anim.clock = (anim.clock + dt) % anim.duration;
    anim.applyFrame(anim.clock);
  }
}
