/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis aquarium. One school of glTF fish inside the solid.
//
// Ownership is DECLARATIVE: each school (leader, mirror copy) is a Repeater3D
// over a model that stays constant for the whole activation, so Qt creates
// one delegate per fish and never recreates them. Nothing here calls
// createObject/destroy.
//
// The .glb read is the expensive part: one RuntimeLoader per fish in the same
// frame blocks the compositor for seconds. Every delegate therefore starts
// with an empty modelFile and a per-delegate Timer flips it to the real URL
// after a short, growing delay. The Repeater3D model is NEVER changed to grow
// the scene: a model change destroys and recreates every delegate, which
// re-parses every file and restarts every clip.
//
// The data model (positions, velocities, breach) lives in fishState and is
// simulated by atlantisSwim.js; the delegates only display it.
// Sections: properties | data | school | step | mirror | breach.

import QtQuick
import QtQuick3D

import "atlantisSwim.js" as Swim
import "atlantisGeometry.js" as Geometry
import "atlantisBehavior.js" as Behavior
import "atlantisConstants.js" as Atlantis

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
  // Registered by the delegates (Qt owns their lifetime).
  property var sceneNodes: []
  property var fishModels: []
  property var fishState: []
  // Per-fish live clip (the delegates bind this array): replaced ONLY on a
  // clip change, so a holder rebuild happens at the event, never per tick.
  property var clipNames: []
  // Simulation clock (seconds): seeded clip/attack schedules run over this
  // clock, independent of wall time.
  property real simClock: 0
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
  property bool debugSpawn: false
  // Opt-in clip trace forwarded to every live fish holder (harness only).
  property bool debugClips: false
  // Does any species carry a non-empty attack clip? Recomputed only when the
  // pool changes: the shipped pool sets attack "" everywhere, so the O(n^2)
  // proximity pass would scan every pair each frame for nothing.
  property bool poolAttacks: false
  readonly property bool simulating: active && !following && fishState.length > 0

  onActiveChanged: active ? initFish() : clearFish()
  onFollowAquariumChanged: if (active)
    initFish()
  onLeaderRevisionChanged: if (active && following)
    revision++
  onFishCountChanged: if (active && !following)
    initFish()
  onFishSizeChanged: if (active && !following)
    initFish()
  onSeedChanged: if (active && !following)
    initFish()
  onFishPoolChanged: {
    aquarium.noteAttacks();
    if (active && !following) {
      initFish();
    }
  }
  Component.onCompleted: {
    aquarium.noteAttacks();
    active ? initFish() : clearFish();
  }

  // ----------------------------------------------------------------- data ---
  function noteAttacks() {
    let any = false;
    for (const entry of aquarium.fishPool) {
      if (entry && typeof entry.attack === "string" && entry.attack.length > 0) {
        any = true;
        break;
      }
    }
    aquarium.poolAttacks = any;
  }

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

  function inradius() {
    const walls = volumeWalls();
    let r = walls.cylinder === true ? walls.radius : walls.apothem;
    if (!Number.isFinite(r) || r <= 0) {
      r = aquarium.solid.faceSize.width / 2;
    }
    return r;
  }

  function budget() {
    return aquarium.solid.faceSize.height * (aquarium.fishSize / 100);
  }

  // Data-only rebuild: spawn points and per-fish state, no QML objects.
  function initFish() {
    // A rebuild starts a fresh clock: a stale dtLast from the previous
    // activation would be reported as the current frame.
    aquarium.simClock = 0;
    aquarium.lastNow = 0;
    aquarium.dtLast = 0.016;
    aquarium.dtMax = 0;
    if (following) {
      fishState = [];
      clipNames = [];
      revision++;
      return;
    }
    if (fishPool.length === 0 || !active) {
      fishState = [];
      clipNames = [];
      revision++;
      return;
    }
    const walls = volumeWalls();
    const n = Math.max(1, Math.min(fishCount, Swim.MAX_FISH));
    Swim.setSeed(seed);
    const size = budget();
    let rs = (seed * 7919 + 1) & 0x7fffffff;
    function draw() {
      rs = (rs * 1103515245 + 12345) & 0x7fffffff;
      return rs / 0x80000000;
    }
    // Spawn spacing uses the BODY estimate (a fish is ~2x its fitted height
    // long), not the height: overlapping births are never acceptable.
    const pts = Swim.spawnPoisson(walls, n, size * 2.2, draw);
    const states = [];
    for (let i = 0; i < n; i++) {
      const entry = fishPool[i % fishPool.length];
      const variant = Swim.fishProportions(i, seed);
      const fish = new Swim.Fish(i, seed + i, inradius(), inradius(), (walls.yMin + walls.yMax) / 2, waterLevel, entry.size);
      fish.variant = variant;
      // Seeded clip rotation / attack cooldown: data only (no QML objects).
      fish.behavior = Behavior.init(seed, i, entry.clips, 0);
      fish.clipName = fish.behavior.current;
      fish.clipChanges = 0;
      fish.attackCount = 0;
      fish.position = Qt.vector3d(pts[i].x, walls.yMin + draw() * (walls.yMax - walls.yMin), pts[i].z);
      // Personal territory: the spawn point plus a fresh height, so each fish
      // owns a patch of the tank instead of the school sweeping it as one
      // mass.
      fish.anchor = Qt.vector3d(pts[i].x, walls.yMin + draw() * (walls.yMax - walls.yMin), pts[i].z);
      states.push(fish);
      if (debugSpawn) {
        console.log("kube-effect spawn" + i + " " + entry.path + " x=" + fish.position.x.toFixed(0) + " y=" + fish.position.y.toFixed(0) + " z=" + fish.position.z.toFixed(0));
      }
    }
    const names = [];
    for (const f of states) {
      names.push(f.clipName);
    }
    aquarium.clipNames = names;
    fishState = states;
    revision++;
  }

  function clearFish() {
    fishState = [];
    clipNames = [];
    revision++;
  }

  function reload() {
    initFish();
  }

  function register(index, node, model) {
    const nodes = sceneNodes.slice();
    const models = fishModels.slice();
    nodes[index] = node;
    models[index] = model;
    sceneNodes = nodes;
    fishModels = models;
  }

  // Trailing holes are trimmed so the registration arrays carry no dead tail
  // (the mirror reads them by index).
  function unregister(index, node) {
    if (sceneNodes[index] !== node) {
      return;
    }
    const nodes = sceneNodes.slice();
    const models = fishModels.slice();
    nodes[index] = null;
    models[index] = null;
    while (nodes.length > 0 && nodes[nodes.length - 1] === null) {
      nodes.pop();
    }
    while (models.length > 0 && models[models.length - 1] === null) {
      models.pop();
    }
    sceneNodes = nodes;
    fishModels = models;
  }

  // --------------------------------------------------------------- school ---
  // The model is the fish count for the whole activation: Qt creates one
  // delegate per fish and never recreates them (a model change resets all).
  Repeater3D {
    model: aquarium.active && !aquarium.following ? aquarium.fishState.length : 0
    delegate: Node {
      id: fishRoot
      required property int index
      // Progressive appearance WITHOUT touching the Repeater3D model: the
      // delegate is created once and only the .glb read is delayed, so Qt
      // never destroys/recreates the fish (a model change resets them all).
      // The delay grows with the index on purpose (40 fish spread over ~4.8 s):
      // a cap would land the remaining loads in one frame, the exact
      // compositor block the stagger exists to avoid.
      property bool shown: false
      Timer {
        interval: index * 120
        running: aquarium.active
        onTriggered: fishRoot.shown = true
      }
      readonly property var fish: aquarium.fishState[index] !== undefined ? aquarium.fishState[index] : null
      readonly property var entry: aquarium.fishPool.length > 0 ? aquarium.fishPool[index % aquarium.fishPool.length] : null
      readonly property var variant: fish !== null ? fish.variant : ({
          height: 1,
          width: 1,
          length: 1
        })
      // A skeleton-driven mesh must NEVER be scaled non-uniformly: the bones
      // inherit the scale, so a wide/tall variant shears the skin and the
      // fins stop matching the clip. Skinned fish get one uniform factor.
      readonly property bool skinned: entry !== null && entry.skinned === true
      scale: skinned ? Qt.vector3d(variant.height, variant.height, variant.height) : Qt.vector3d(variant.length, 1, variant.width)
      InteriorModel {
        id: fishModel
        sceneParent: fishRoot
        modelFile: fishRoot.shown && fishRoot.entry !== null ? Qt.resolvedUrl("../" + fishRoot.entry.path) : ""
        // Live per-fish clip: the array is replaced only when a fish CHANGES
        // clip, so the holder rebuilds at the event and its own clock keeps
        // running between changes. Fallback = the species resting clip.
        clipName: aquarium.clipNames[index] !== undefined ? aquarium.clipNames[index] : (fishRoot.entry !== null && fishRoot.entry.clips !== undefined && fishRoot.entry.clips.length > 0 ? fishRoot.entry.clips[0] : "")
        playback: fishRoot.entry !== null ? fishRoot.entry.static !== true : false
        fitHeight: aquarium.budget() * fishRoot.variant.height
        fitWidth: aquarium.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height
        fitDepth: aquarium.budget() * Atlantis.FISH_BODY_ASPECT * fishRoot.variant.height
        spinActive: false
        mirrorCopy: false
        // Spread the clip phase across the school: no two fish flap in sync.
        phaseOffset: aquarium.fishState.length > 0 ? index / aquarium.fishState.length : 0
        debugClip: aquarium.debugClips
      }
      Component.onCompleted: aquarium.register(index, fishRoot, fishModel)
      Component.onDestruction: aquarium.unregister(index, fishRoot)
    }
  }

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
    aquarium.simClock += dt;
    const simNow = aquarium.simClock;
    const bodies = [];
    const lengths = [];
    const radii = [];
    const halfHeights = [];
    let maxBody = 0;
    for (let i = 0; i < fishState.length; i++) {
      // Collision and containment come from the REAL post-fit extents the
      // holder reports. The contain-fit box is the body (height x
      // height*FISH_BODY_ASPECT), so a species fills it and the extents cover
      // head and tail; until the first bounds exist the same box is assumed.
      const md = fishModels[i];
      const ex = md !== null && md !== undefined && md.xExtent > 0 ? md.xExtent : 0;
      const ez = md !== null && md !== undefined && md.zExtent > 0 ? md.zExtent : 0;
      const ey = md !== null && md !== undefined && md.yExtent > 0 ? md.yExtent : 0;
      // Horizontal bounding circle of the body as it is REALLY drawn: the
      // containment must clear the head and the tail, not just the centre of mass.
      const radius = ex > 0 && ez > 0 ? 0.5 * Math.sqrt(ex * ex + ez * ez) : aquarium.budget() * Atlantis.FISH_BODY_ASPECT * 0.6;
      const halfHeight = ey > 0 ? 0.5 * ey : aquarium.budget() * 0.5;
      // Separation distance: the longest visible side (the body length), or
      // the assumed box while the holder has no bounds.
      const body = ex > 0 || ez > 0 || ey > 0 ? Math.max(ex, ey, ez) : aquarium.budget() * Atlantis.FISH_BODY_ASPECT;
      bodies.push(body);
      lengths.push(body);
      radii.push(radius);
      halfHeights.push(halfHeight);
      maxBody = Math.max(maxBody, body);
    }
    // Crowd cap: a separation nobody can satisfy is worse than a smaller
    // one (the relaxation would give up and leave overlaps). The tank area
    // bounds the pair distance each fish can claim.
    const area = Math.PI * inradius() * inradius();
    const sepCap = fishState.length > 0 ? 0.42 * Math.sqrt(area / fishState.length) : Infinity;
    for (let i = 0; i < bodies.length; i++) {
      bodies[i] = Math.min(bodies[i], sepCap / 1.4);
    }
    const grid = fishState.length > 8 ? Swim.buildGrid(fishState, Math.max(Swim.PERCEPTION_RADIUS, maxBody * 3)) : null;
    if (breachOn) {
      const bs = breachState;
      // Per-species gate: the shark and both turtles never leave the water.
      // Retry a few picks so an ineligible species does not waste the event.
      let pick = -1;
      for (let attempt = 0; attempt < 4 && pick < 0; attempt++) {
        const candidate = Swim.breachSchedulerTick(bs, attempt === 0 ? dt : 0, attempt === 0 ? breachRate : 100, fishState.length, Swim.frandom);
        if (candidate < 0) {
          break;
        }
        const entry = fishPool[candidate % fishPool.length];
        const f = fishState[candidate];
        const eligible = (entry === undefined || entry.jump !== false) && f && !f.breach && f.position.y < walls.surfaceY - 10;
        if (eligible) {
          pick = candidate;
        }
      }
      if (pick >= 0) {
        const f = fishState[pick];
        if (f) {
          const b = Swim.startBreach(f, walls.surfaceY, walls.surfaceY - walls.yMin, Swim.frandom);
          b.t0 = now / 1000;
          // Keep the ENTRY, not an index: trimming the log would shift it.
          b.logEntry = {
            fish: pick,
            t: b.t0,
            apex: 0,
            dur: 0
          };
          breachLog.push(b.logEntry);
          // Diagnostics only: keep the most recent 64 jumps.
          if (breachLog.length > 64) {
            breachLog.splice(0, breachLog.length - 64);
          }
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
      const breachEntry = wasBreaching ? fish.breach.logEntry : undefined;
      // Constant cruise: the clip clock wraps, so any speed modulation keyed
      // to it reads as a repeated surge (small jumps in a loop).
      // Cruise breathing: a slow per-fish sine (period 8-15 s) so a fish
      // accelerates and coasts instead of gliding at one frozen speed.
      const phaseMod = 1 + 0.22 * Math.sin(2 * Math.PI * (simNow / Math.max(4, fish.speedPeriod)) + fish.speedPhase);
      const s = Swim.step(fish, fishState, walls, levelY, waterLevel, fishSpeed * phaseMod, bodies[i], grid, dt, radii[i], halfHeights[i]);
      if (wasBreaching && !fish.breach) {
        splash(fish.position.x, fish.position.z, walls.surfaceY);
        if (breachEntry !== undefined && breachEntry !== null && breachEntry.dur === 0) {
          breachEntry.apex = breachMaxY - walls.surfaceY;
          breachEntry.dur = now / 1000 - breachT0;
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
    Swim.resolveOverlaps(fishState, walls, bodies, radii, halfHeights);
    // Clip rotation + proximity attack (data only, seeded): the swimmers are
    // already integrated and de-overlapped, so a clip event never touches the
    // trajectories. Bodies fall back to the size budget before model bounds
    // are valid (so the 1.2-body range still means something).
    let clipChanged = false;
    const liveLengths = [];
    for (let i = 0; i < fishState.length; i++) {
      liveLengths.push(lengths[i] > 0 ? lengths[i] : aquarium.budget() * 2);
    }
    for (let i = 0; i < fishState.length; i++) {
      const fish = fishState[i];
      const entry = fishPool[i % fishPool.length];
      if (Behavior.tickAttackEnd(fish.behavior, simNow)) {
        fish.clipName = fish.behavior.current;
        fish.clipChanges++;
        clipChanged = true;
      }
      const next = Behavior.tick(fish.behavior, entry.clips, dt, simNow);
      if (next !== "") {
        fish.clipName = next;
        fish.clipChanges++;
        clipChanged = true;
      }
    }
    // Proximity attack (O(n^2)) runs only when some species carries an
    // attack clip: tickAttackEnd above still ends an attack that started.
    if (aquarium.poolAttacks) {
      for (let i = 0; i < fishState.length; i++) {
        const a = fishState[i];
        if (a.breach) {
          continue;
        }
        for (let j = i + 1; j < fishState.length; j++) {
          const b = fishState[j];
          if (b.breach) {
            continue;
          }
          const dx = a.position.x - b.position.x;
          const dy = a.position.y - b.position.y;
          const dz = a.position.z - b.position.z;
          const distance = Math.sqrt(dx * dx + dy * dy + dz * dz);
          if (!Behavior.inAttackRange(distance, liveLengths[i], liveLengths[j])) {
            continue;
          }
          // Only the fish with more energy (higher cruise speed) may strike.
          const faster = a.speed >= b.speed ? a : b;
          const pairEntry = fishPool[faster.index % fishPool.length];
          const attack = Behavior.tryAttack(faster.behavior, pairEntry.attack, simNow);
          if (attack !== "") {
            faster.clipName = attack;
            faster.attackCount++;
            clipChanged = true;
          }
        }
      }
    }
    if (clipChanged) {
      const names = [];
      for (let i = 0; i < fishState.length; i++) {
        names.push(fishState[i].clipName);
      }
      aquarium.clipNames = names;
    }
    // Direct node write: the swim clock IS the render cadence.
    for (let i = 0; i < fishState.length; i++) {
      const node = sceneNodes[i];
      if (!node) {
        continue;
      }
      const fish = fishState[i];
      const entry = fishPool[i % fishPool.length];
      const s = poses[i];
      node.position = fish.position;
      // Quaternion composition, not euler angles: eulerRotation is ordered
      // YXZ, so a yawed fish would pitch/roll about WORLD axes and its lateral
      // tail sway would read as up/down. Yaw about world Y, then pitch about
      // the fish's OWN lateral axis, then the per-species roll.
      const yawDeg = Swim.headingToYawDeg(s.yaw * 180 / Math.PI, entry.axis || "Zp");
      // A rotation about +X maps the model's forward (+Z) to (0, -sin, cos):
      // a POSITIVE angle points the nose DOWN. fish.pitch is the climb angle
      // (negative while ascending, see Swim.step/breachStep), so the node needs
      // the SAME sign: negating it made every breach leave the water tail
      // first and dive back nose-down.
      const pitchDeg = s.pitch * 180 / Math.PI + (entry.pitchOff || 0);
      const yawQ = axisAngle(0, 1, 0, yawDeg);
      const pitchQ = axisAngle(1, 0, 0, pitchDeg);
      const rollQ = axisAngle(0, 0, 1, entry.roll || 0);
      node.rotation = yawQ.times(pitchQ).times(rollQ);
    }
  }

  // --------------------------------------------------------------- mirror ---
  // The reflected school copies the leader transforms (no second Boids, no
  // second file read): bindings only, Qt owns the delegates.
  Repeater3D {
    model: aquarium.active && aquarium.following && aquarium.followAquarium !== null && aquarium.followAquarium !== undefined ? aquarium.followAquarium.fishState.length : 0
    delegate: Node {
      id: mirrorRoot
      required property int index
      readonly property var leaderNode: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined && aquarium.followAquarium.sceneNodes[index] !== undefined ? aquarium.followAquarium.sceneNodes[index] : null
      readonly property var leaderModel: aquarium.followAquarium !== null && aquarium.followAquarium !== undefined && aquarium.followAquarium.fishModels[index] !== undefined ? aquarium.followAquarium.fishModels[index] : null
      position: leaderNode !== null ? leaderNode.position : Qt.vector3d(0, 0, 0)
      rotation: leaderNode !== null ? leaderNode.rotation : Qt.quaternion(1, 0, 0, 0)
      scale: leaderNode !== null ? leaderNode.scale : Qt.vector3d(1, 1, 1)
      InteriorModel {
        id: mirrorModel
        sceneParent: mirrorRoot
        modelFile: mirrorRoot.leaderModel !== null && mirrorRoot.leaderModel !== undefined ? mirrorRoot.leaderModel.modelFile : ""
        playback: false
        mirrorCopy: true
        mirrorStrength: aquarium !== undefined && aquarium !== null ? aquarium.mirrorStrength : 1
        fitHeight: mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitHeight : 0
        fitWidth: mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitWidth : 0
        fitDepth: mirrorRoot.leaderModel !== null ? mirrorRoot.leaderModel.fitDepth : 0
        spinActive: false
      }
      Component.onCompleted: aquarium.register(index, mirrorRoot, mirrorModel)
      Component.onDestruction: aquarium.unregister(index, mirrorRoot)
    }
  }

  // Unit quaternion for a rotation of 'deg' about the given axis.
  function axisAngle(x, y, z, deg) {
    const half = deg * Math.PI / 360;
    const s = Math.sin(half);
    return Qt.quaternion(Math.cos(half), x * s, y * s, z * s);
  }

  // --------------------------------------------------------------- breach ---
  function splash(x, z, surfaceY) {
    if (splashTarget) {
      splashTarget.splash(x, z, surfaceY, 3);
    }
  }
}
