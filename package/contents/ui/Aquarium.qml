/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis aquarium, clean-room rewrite. One school of glTF fish inside the
// solid: Poisson spawn over the real footprint, classic Boids (atlantisSwim)
// integrated with real dt, direct node writes at the swim clock, per-species
// orientation offsets, optional breach parabola, and a mirror follower that
// copies the leader transforms (no second simulation, no second file read).
// Sections: properties | spawn | step | nodes | mirror | breach | diagnostics.

import QtQuick
import QtQuick3D

import "atlantisSwim.js" as Swim
import "atlantisGeometry.js" as Geometry

// qmllint: solid is Cube at runtime; holders/nodes are concrete types.
// qmllint disable missing-property

Node {
  id: aquarium

  required property Node solid

  // ---------------------------------------------------------- properties ---
  property int fishCount: 10
  property int fishSize: 14
  property real fishSpeed: 1.0
  property int seed: 0
  property real waterLevel: 80
  property bool active: false
  property var fishPool: []
  property var sceneNodes: []
  property var fishModels: []
  property var fishState: []
  // Mirror follower input (FloorMirror binds the leader Aquarium).
  property var followAquarium: null
  readonly property bool following: followAquarium !== null && followAquarium !== undefined
  property int revision: 0
  property int leaderRevision: following ? followAquarium.revision : -1
  property real mirrorStrength: 1
  property real waveAmpBound: 0
  property bool breachOn: false
  property int breachRate: 30
  property var breachState: ({
      in: 4
    })
  property int breachEvents: 0
  property var breachLog: []
  property var splashTarget: null
  property real lastNow: 0
  property real dtLast: 0.016
  property real dtMax: 0
  property bool emptyWarned: false
  property bool debugSpawn: false
  property bool playbackPaused: false
  readonly property bool simulating: active && !following && fishState.length > 0

  onActiveChanged: active ? initFish() : clearFish()
  onFollowAquariumChanged: if (active)
    initFish()
  onLeaderRevisionChanged: if (active && following)
    syncFollowers()
  onFishCountChanged: if (active && !following)
    reload()
  onFishSizeChanged: if (active && !following)
    reload()
  onSeedChanged: if (active && !following)
    reload()
  onFishPoolChanged: if (active && !following)
    reload()
  Component.onCompleted: active ? initFish() : clearFish()

  // --------------------------------------------------------------- spawn ---
  // Usable volume walls: face half-planes / drum radius + water band.
  function volumeWalls() {
    const s = aquarium.solid;
    const halfY = s.faceSize.height / 2;
    const surfaceY = -halfY + (aquarium.waterLevel / 100) * 2 * halfY;
    const yMin = -halfY + Math.max(10, halfY * 0.08);
    const yMax = Math.max(yMin + 10, Math.min(surfaceY - Math.max(8, halfY * 0.05), surfaceY - Math.max(4, (surfaceY + halfY) * 0.06) - aquarium.waveAmpBound));
    const cyl = s.cylinderActive === true;
    const walls = cyl ? {
      cylinder: true,
      radius: s.cylinderRadius,
      azimuth0: s.faceAzimuth(0)
    } : {
      sides: s.geometryCount,
      apothem: s.faceDistance,
      azimuth0: s.faceAzimuth(0)
    };
    walls.yMin = yMin;
    walls.yMax = yMax;
    walls.surfaceY = surfaceY;
    walls.topY = halfY - 6;
    walls.perception = (cyl ? walls.radius : walls.apothem) * 0.5;
    return walls;
  }

  function initFish() {
    clearFish();
    if (following) {
      syncFollowers();
      return;
    }
    if (fishPool.length === 0) {
      console.warn("kube-effect: Atlantis fish pool empty; nothing swims");
      return;
    }
    const comp = Qt.createComponent(Qt.resolvedUrl("InteriorModel.qml"));
    if (comp.status !== Component.Ready) {
      console.warn("kube-effect: Atlantis fish model unavailable: " + comp.errorString());
      return;
    }
    const walls = volumeWalls();
    const halfY = aquarium.solid.faceSize.height / 2;
    let inradius = walls.cylinder === true ? walls.radius : walls.apothem;
    if (!Number.isFinite(inradius) || inradius <= 0) {
      inradius = aquarium.solid.faceSize.width / 2;
    }
    const n = Math.max(1, Math.min(fishCount, Swim.MAX_FISH));
    Swim.setSeed(seed);
    const budget = halfY * 2 * (fishSize / 100);
    let rs = (seed * 7919 + 1) & 0x7fffffff;
    function draw() {
      rs = (rs * 1103515245 + 12345) & 0x7fffffff;
      return rs / 0x80000000;
    }
    const pts = Swim.spawnPoisson(walls, n, budget, draw);
    const nodes = [];
    const models = [];
    const states = [];
    for (let i = 0; i < n; i++) {
      const entry = fishPool[i % fishPool.length];
      const variant = Swim.fishProportions(i, seed);
      const node = Qt.createQmlObject('import QtQuick3D; Node {}', aquarium);
      node.parent = aquarium;
      node.scale = Qt.vector3d(variant.length, 1, variant.width);
      nodes.push(node);
      const model = comp.createObject(aquarium, {
        sceneParent: node
      });
      model.modelFile = Qt.resolvedUrl("../" + entry.path);
      model.clipName = entry.clip;
      model.playback = entry.static !== true;
      model.fitHeight = budget * variant.height;
      model.fitWidth = inradius * 1.8;
      model.fitDepth = inradius * 1.8;
      model.spinActive = false;
      model.mirrorCopy = false;
      models.push(model);
      const fish = new Swim.Fish(i, seed + i, inradius, inradius, (walls.yMin + walls.yMax) / 2, waterLevel, entry.size);
      fish.variant = variant;
      fish.position = Qt.vector3d(pts[i].x, walls.yMin + draw() * (walls.yMax - walls.yMin), pts[i].z);
      states.push(fish);
      if (debugSpawn) {
        console.log("kube-effect spawn" + i + " " + entry.path + " x=" + fish.position.x.toFixed(0) + " y=" + fish.position.y.toFixed(0) + " z=" + fish.position.z.toFixed(0));
      }
    }
    sceneNodes = nodes;
    fishModels = models;
    fishState = states;
    revision++;
    if (active && states.length === 0 && !emptyWarned) {
      emptyWarned = true;
      console.warn("kube-effect: Atlantis active but the school is empty; nothing swims");
    }
  }

  function clearFish() {
    for (const m of fishModels) {
      if (m) {
        m.destroy();
      }
    }
    for (const nd of sceneNodes) {
      if (nd) {
        nd.destroy();
      }
    }
    fishModels = [];
    sceneNodes = [];
    fishState = [];
    revision++;
  }

  function reload() {
    initFish();
  }

  // ---------------------------------------------------------------- step ---
  function step() {
    if (!simulating) {
      return;
    }
    const walls = volumeWalls();
    const levelY = (walls.yMin + walls.yMax) / 2;
    const now = Date.now();
    const dt = lastNow === 0 ? 1 / 62.5 : Math.min(0.05, Math.max(0.001, (now - lastNow) / 1000));
    lastNow = now;
    dtLast = dt;
    dtMax = Math.max(dtMax, dt);
    const bodies = [];
    let maxBody = 0;
    for (let i = 0; i < fishState.length; i++) {
      const m = fishModels[i];
      const v = fishState[i].variant;
      const body = m && m.boundsValid ? Math.max(m.xExtent * v.length, m.zExtent * v.width) : 0;
      bodies.push(body);
      maxBody = Math.max(maxBody, body);
    }
    const grid = fishState.length > 8 ? Swim.buildGrid(fishState, Math.max(Swim.PERCEPTION_RADIUS, maxBody * 3)) : null;
    if (breachOn) {
      const bs = breachState;
      const pick = Swim.breachSchedulerTick(bs, dt, breachRate, fishState.length, Swim.frandom);
      breachState = bs;
      if (pick >= 0) {
        const f = fishState[pick];
        if (f && !f.breach && f.position.y < walls.surfaceY - 10) {
          const b = Swim.startBreach(f, walls.surfaceY, walls.surfaceY - walls.yMin, Swim.frandom);
          b.t0 = now / 1000;
          breachLog.push({
            fish: pick,
            t: b.t0,
            apex: 0,
            dur: 0
          });
          breachEvents++;
        }
      }
    }
    const poses = [];
    for (let i = 0; i < fishState.length; i++) {
      const fish = fishState[i];
      const entry = fishPool[i % fishPool.length];
      const wasBreaching = fish.breach !== null && fish.breach !== undefined;
      const breachMaxY = wasBreaching ? fish.breach.maxY : 0;
      const breachT0 = wasBreaching ? fish.breach.t0 : 0;
      const md = fishModels[i];
      const rootMotion = md && md.rootReport && md.rootReport.channels > 0 && md.duration > 0;
      const phaseMod = rootMotion ? 1 + 0.12 * Math.sin(2 * Math.PI * md.clockNow / md.duration) : 1;
      const s = Swim.step(fish, fishState, walls, levelY, waterLevel, fishSpeed * phaseMod, bodies[i], grid, dt);
      if (wasBreaching && !fish.breach) {
        splash(fish.position.x, fish.position.z, walls.surfaceY);
        const last = breachLog[breachLog.length - 1];
        if (last !== undefined && last.dur === 0) {
          last.apex = breachMaxY - walls.surfaceY;
          last.dur = now / 1000 - breachT0;
        }
      }
      poses.push(s);
      if (fish.breach && !fish.breach.out && fish.position.y > walls.surfaceY) {
        fish.breach.out = true;
        splash(fish.position.x, fish.position.z, walls.surfaceY);
      }
    }
    // Hard non-overlap pass before any node write: two fish never share the
    // same space (the soft separation alone can be overruled by cohesion).
    Swim.resolveOverlaps(fishState, walls, bodies);
    for (let i = 0; i < fishState.length; i++) {
      const fish = fishState[i];
      const entry = fishPool[i % fishPool.length];
      const md = fishModels[i];
      const s = poses[i];
      // Direct node write: the swim clock IS the render cadence.
      const node = sceneNodes[i];
      node.position = fish.position;
      const sway = md && md.pairCount === 0 ? 4 * Math.sin(2 * Math.PI * 0.8 * (now / 1000) + i) : 0;
      node.eulerRotation = Qt.vector3d(-s.pitch * 180 / Math.PI + (entry.pitchOff || 0), Swim.headingToYawDeg(s.yaw * 180 / Math.PI, entry.axis || "Zp") + sway, entry.roll || 0);
    }
  }

  // --------------------------------------------------------------- mirror ---
  function syncFollowers() {
    clearFish();
    const leader = followAquarium;
    if (!leader) {
      return;
    }
    const comp = Qt.createComponent(Qt.resolvedUrl("InteriorModel.qml"));
    if (comp.status !== Component.Ready) {
      return;
    }
    const nodes = [];
    const models = [];
    for (let i = 0; i < leader.sceneNodes.length; i++) {
      const src = leader.sceneNodes[i];
      const srcModel = leader.fishModels[i];
      if (!src || !srcModel) {
        continue;
      }
      const node = Qt.createQmlObject('import QtQuick3D; Node {}', aquarium);
      node.parent = aquarium;
      node.position = Qt.binding(() => src.position);
      node.eulerRotation = Qt.binding(() => src.eulerRotation);
      node.scale = Qt.binding(() => src.scale);
      nodes.push(node);
      const model = comp.createObject(aquarium, {
        sceneParent: node
      });
      model.modelFile = srcModel.modelFile;
      model.playback = false;
      model.mirrorCopy = true;
      model.mirrorStrength = Qt.binding(() => aquarium.mirrorStrength);
      model.fitHeight = Qt.binding(() => srcModel.fitHeight);
      model.fitWidth = Qt.binding(() => srcModel.fitWidth);
      model.fitDepth = Qt.binding(() => srcModel.fitDepth);
      model.spinActive = false;
      models.push(model);
    }
    sceneNodes = nodes;
    fishModels = models;
    revision++;
  }

  // --------------------------------------------------------------- breach ---
  function splash(x, z, surfaceY) {
    if (splashTarget) {
      splashTarget.splash(x, z, surfaceY, 3);
    }
  }
}
