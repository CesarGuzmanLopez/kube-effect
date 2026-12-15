/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Aquarium school plan: fish spawn (seeded Poisson placement), per-species
// rest and breach schedules, and the data-only lifecycle helpers. The school
// root owns the state properties and delegates the rules here.

import QtQuick

import "../../domain/aquarium/atlantisSwim.js" as Swim
import "../../domain/aquarium/atlantisBehavior.js" as Behavior
import "../../domain/aquarium/atlantisConstants.js" as Atlantis

// qmllint: school is the live Aquarium root passed by the holder.
// qmllint disable missing-property

QtObject {
  id: plan

  property var school: null

  // The species' own rest clip, when the pack ships one.
  function restClip(entry) {
    const clips = entry !== null && entry !== undefined && entry.clips !== undefined ? entry.clips : [];
    for (const name of clips) {
      if (name === "Idle" || name === "idle" || name === "Rest") {
        return name;
      }
    }
    return "";
  }

  // Drop a fish to the sand: seeded rim spot, rest clip, reduced gain. Spots
  // closer than 1.2 bodies to another rest redraw (4 tries); the schedule
  // re-arms either way. Returns whether the clip changed.
  function startRest(index, fish, walls, halfHeight, now) {
    const rng = fish.behavior.rng;
    const half = Number.isFinite(halfHeight) ? halfHeight : plan.school.budget() * 0.5;
    const minSep = 2.4 * half * Atlantis.FISH_BODY_ASPECT;
    const radius = plan.school.inradiusFrom(walls);
    let spot = null;
    for (let attempt = 0; attempt < 4 && spot === null; attempt++) {
      const az = 2 * Math.PI * rng.next();
      const rad = radius * (0.78 + 0.10 * rng.next());
      const x = Math.cos(az) * rad;
      const z = Math.sin(az) * rad;
      if (Swim.restSpotFree(x, z, plan.school.fishState, minSep, index)) {
        spot = {
          x: x,
          z: z
        };
      }
    }
    const hold = Number.isFinite(fish.behavior.rest.hold) ? fish.behavior.rest.hold : 4;
    Behavior.restArmed(fish.behavior, now, rng);
    if (spot === null) {
      return false;
    }
    fish.rest = {
      x: spot.x,
      z: spot.z,
      y: walls.yMin + half + 1,
      phase: "descend",
      start: now,
      hold: hold,
      holdLeft: hold
    };
    // Replace the gains array only: the model and the fish objects stay.
    const gains = plan.school.fishGains.slice();
    gains[index] = 0.35;
    plan.school.fishGains = gains;
    const clip = plan.restClip(plan.school.fishPool[index % plan.school.fishPool.length]);
    if (clip === "" || fish.clipName === clip) {
      return false;
    }
    fish.clipName = clip;
    return true;
  }

  // Leave the sand: scheduled clip, full gain. A wake keeps a tighter line
  // (regain 1.0) than a finished hold (1.5).
  function endRest(fish, regain) {
    fish.rest = null;
    fish.regain = regain === undefined ? 1.5 : regain;
    fish.clipName = fish.behavior.current;
    const gains = plan.school.fishGains.slice();
    gains[fish.index] = 1;
    plan.school.fishGains = gains;
  }

  // Species that may leap (jump !== false), outside the surface band and not
  // already jumping or resting.
  function breachEligible(index, walls) {
    const f = plan.school.fishState[index];
    if (!f) {
      return false;
    }
    const entry = plan.school.fishPool[index % plan.school.fishPool.length];
    return (entry === undefined || entry.jump !== false) && !f.breach && !f.rest && f.position.y < walls.surfaceY - 10;
  }

  // Start one jump and record its log entry (scheduled event or spin panic).
  function startJump(index, walls, nowMs) {
    const f = plan.school.fishState[index];
    if (!f) {
      return false;
    }
    // The arc takes 10-20 % of the air under the lid, so the visible body
    // never pokes through the top cap.
    const md = plan.school.fishModels[index];
    const ey = md !== null && md !== undefined && md.yExtent > 0 ? md.yExtent : 0;
    const vh = f.variant !== null && f.variant !== undefined && Number.isFinite(f.variant.height) && f.variant.height > 0 ? f.variant.height : 1;
    const half = ey > 0 ? 0.5 * ey : plan.school.budget() * vh * 0.5;
    const headroom = Math.max(10, walls.topY - walls.surfaceY - half);
    const usable = Math.max(10, Math.min(walls.surfaceY - walls.yMin, headroom));
    // walls carries the envelope: the lid and, on a live globe, the ball.
    const b = Swim.startBreach(f, walls.surfaceY, usable, Swim.frandom, walls);
    b.t0 = nowMs / 1000;
    // Keep the entry, not an index: trimming the log would shift it.
    b.logEntry = {
      fish: index,
      t: b.t0,
      apex: 0,
      dur: 0
    };
    f.bankReset = true;
    return true;
  }

  // Data-only rebuild: spawn points and per-fish state, no QML objects.
  function initFish() {
    // A rebuild resets the clock: a stale dtLast would read as this frame.
    plan.school.simClock = 0;
    plan.school.dtLast = 0.016;
    plan.school.dtMax = 0;
    if (plan.school.following) {
      plan.school.fishState = [];
      plan.school.clipNames = [];
      plan.school.fishGains = [];
      return;
    }
    if (plan.school.fishPool.length === 0 || !plan.school.active) {
      plan.school.fishState = [];
      plan.school.clipNames = [];
      plan.school.fishGains = [];
      return;
    }
    const walls = plan.school.volumeWalls();
    const n = Math.max(1, Math.min(plan.school.fishCount, Swim.MAX_FISH));
    Swim.setSeed(plan.school.seed);
    const size = plan.school.budget();
    let rs = (plan.school.seed * 7919 + 1) & 0x7fffffff;
    function draw() {
      rs = (rs * 1103515245 + 12345) & 0x7fffffff;
      return rs / 0x80000000;
    }
    // Spawn spacing uses the body estimate (~2x the fitted height) so
    // births never overlap.
    const pts = Swim.spawnPoisson(walls, n, size * 2.2, draw);
    const states = [];
    for (let i = 0; i < n; i++) {
      const entry = plan.school.fishPool[i % plan.school.fishPool.length];
      const variant = Swim.fishProportions(i, plan.school.seed);
      const r = plan.school.inradius();
      const fish = new Swim.Fish(i, plan.school.seed + i, r, r, (walls.yMin + walls.yMax) / 2, plan.school.waterLevel, entry.size);
      fish.variant = variant;
      // Seeded clip rotation / attack cooldown: data only (no QML objects).
      fish.behavior = Behavior.init(plan.school.seed, i, entry.clips, 0);
      fish.clipName = fish.behavior.current;
      fish.clipChanges = 0;
      fish.attackCount = 0;
      fish.rest = null;
      // Surge multiplier (1 = cruise) and the bank yaw history (null resets).
      fish.surge = 1;
      fish.surgeLeft = 0;
      fish.bankYaw = null;
      fish.bankReset = true;
      fish.position = Qt.vector3d(pts[i].x, walls.yMin + draw() * (walls.yMax - walls.yMin), pts[i].z);
      states.push(fish);
    }
    const names = [];
    const gains = [];
    for (let i = 0; i < states.length; i++) {
      names.push(states[i].clipName);
      gains.push(1);
    }
    plan.school.clipNames = names;
    plan.school.fishGains = gains;
    plan.school.fishState = states;
  }

  function clearFish() {
    plan.school.fishState = [];
    plan.school.clipNames = [];
    plan.school.fishGains = [];
  }
}
