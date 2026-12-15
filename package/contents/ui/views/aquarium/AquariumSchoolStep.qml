/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Aquarium school step: one Boids tick over the school state (surge, rest,
// breach, steering, overlap, clips, attacks) plus the direct node write and
// the per-fish pose scratch. The school root owns the properties and clock.

import QtQuick

import "../../domain/aquarium/atlantisSwim.js" as Swim
import "../../domain/aquarium/atlantisBehavior.js" as Behavior
import "../../domain/aquarium/atlantisConstants.js" as Atlantis

// qmllint: school is the live Aquarium root and schoolPlan its plan helper.
// qmllint disable missing-property

QtObject {
  id: step

  property var school: null
  property var schoolPlan: null
  property var splashTarget: null

  // Step scratch, allocated once and refilled in place every tick; entries
  // are consumed within the same tick.
  property var scratchBodies: []
  property var scratchLengths: []
  property var scratchRadii: []
  property var scratchHalfHeights: []
  property var scratchLiveLengths: []
  property var scratchEligible: []
  property var scratchPoses: []

  // Reused pose slot per fish: written and read within the same tick.
  function poseFor(index) {
    let pose = step.scratchPoses[index];
    if (pose === undefined) {
      pose = {
        position: null,
        velocity: null,
        yaw: 0,
        pitch: 0,
        speed: 0
      };
      step.scratchPoses[index] = pose;
    }
    return pose;
  }

  function axisAngle(x, y, z, deg) {
    const half = deg * Math.PI / 360;
    const s = Math.sin(half);
    return Qt.quaternion(Math.cos(half), x * s, y * s, z * s);
  }

  function splash(x, z, surfaceY) {
    if (step.splashTarget) {
      step.splashTarget.splash(x, z, surfaceY, 3);
    }
  }

  // Interior.tickAll owns dt and passes the elapsed time between swim passes
  // (rdt x swimEvery), so stride skips keep px/s constant; the 200 ms clamp
  // guards a suspended compositor.
  function stepSim(dtIn) {
    if (!step.school.simulating) {
      return;
    }
    const fishState = step.school.fishState;
    const fishModels = step.school.fishModels;
    const fishPool = step.school.fishPool;
    const walls = step.school.volumeWalls();
    const levelY = (walls.yMin + walls.yMax) / 2;
    const now = Date.now();
    const dt = Math.min(0.2, Math.max(0.001, Number.isFinite(dtIn) ? dtIn : 1 / 62.5));
    step.school.dtLast = dt;
    step.school.dtMax = Math.max(step.school.dtMax, dt);
    step.school.simClock += dt;
    const simNow = step.school.simClock;
    // Hoisted per step: budget()/inradius() would re-read the walls.
    const budget = step.school.budget();
    const inradius = step.school.inradiusFrom(walls);
    const boost = 1 + 1.6 * step.school.disturbance;
    // Scratch arrays: resized in place, never allocated per tick.
    const bodies = step.scratchBodies;
    const lengths = step.scratchLengths;
    const radii = step.scratchRadii;
    const halfHeights = step.scratchHalfHeights;
    const count = fishState.length;
    bodies.length = count;
    lengths.length = count;
    radii.length = count;
    halfHeights.length = count;
    let maxBody = 0;
    for (let i = 0; i < fishState.length; i++) {
      // Real post-fit extents; before the first bounds the contain-fit box
      // (height x FISH_BODY_ASPECT) is assumed.
      const fish = fishState[i];
      const md = fishModels[i];
      const ex = md !== null && md !== undefined && md.xExtent > 0 ? md.xExtent : 0;
      const ez = md !== null && md !== undefined && md.zExtent > 0 ? md.zExtent : 0;
      const ey = md !== null && md !== undefined && md.yExtent > 0 ? md.yExtent : 0;
      // The sprite fallback has no holder bounds: it sizes from the budget.
      const vh = fish.variant !== null && fish.variant !== undefined && Number.isFinite(fish.variant.height) && fish.variant.height > 0 ? fish.variant.height : 1;
      const spriteSide = budget * Atlantis.FISH_BODY_ASPECT * vh;
      // Contain the visible body, not the transparent square: a yawed quad
      // sweeps its half diagonal, so the horizontal radius must clear head
      // and tail while halfHeight keeps the body between floor and lid.
      const bodyHeight = budget * vh;
      const spriteRadius = 0.5 * Math.sqrt(spriteSide * spriteSide + bodyHeight * bodyHeight);
      const radius = ex > 0 && ez > 0 ? 0.5 * Math.sqrt(ex * ex + ez * ez) : spriteRadius;
      const halfHeight = ey > 0 ? 0.5 * ey : bodyHeight * 0.5;
      const body = ex > 0 || ez > 0 || ey > 0 ? Math.max(ex, ey, ez) : spriteSide;
      bodies[i] = body;
      lengths[i] = body;
      radii[i] = radius;
      halfHeights[i] = halfHeight;
      maxBody = Math.max(maxBody, body);
    }
    // Crowd cap: the tank area bounds the separation each fish can claim.
    const area = Math.PI * inradius * inradius;
    const sepCap = fishState.length > 0 ? 0.42 * Math.sqrt(area / fishState.length) : Infinity;
    for (let i = 0; i < bodies.length; i++) {
      bodies[i] = Math.min(bodies[i], sepCap / 1.4);
    }
    const grid = fishState.length > 8 ? Swim.buildGrid(fishState, Math.max(Swim.PERCEPTION_RADIUS, maxBody * 3)) : null;
    if (step.school.breachOn) {
      // Eligible indexes only: species with jump:false never swallow a jump
      // event.
      const eligible = step.scratchEligible;
      eligible.length = 0;
      for (let i = 0; i < fishState.length; i++) {
        if (step.schoolPlan.breachEligible(i, walls)) {
          eligible.push(i);
        }
      }
      const pick = Behavior.pickEligible(step.school.breachState, eligible, step.school.breachRate, dt, Swim.frandom);
      if (pick >= 0) {
        step.schoolPlan.startJump(pick, walls, now);
      }
    }
    // Fast spin: panic jumps at disturbance * 0.35 per second (dt-scaled),
    // among seeded eligible fish only.
    if (step.school.disturbance > 0.05 && Swim.frandom() < step.school.disturbance * 0.35 * dt) {
      const n = fishState.length;
      const start = n > 0 ? Math.floor(Swim.frandom() * n) % n : 0;
      for (let k = 0; k < n; k++) {
        const idx = (start + k) % n;
        if (step.schoolPlan.breachEligible(idx, walls)) {
          step.schoolPlan.startJump(idx, walls, now);
          break;
        }
      }
    }
    const poses = step.scratchPoses;
    let clipChanged = false;
    // Jacobi update, seeded shuffled order: steering reads the pre-tick
    // snapshot, so a turn cannot propagate through the school in one frame.
    const order = Swim.beginTick(fishState);
    for (let k = 0; k < order.length; k++) {
      const i = order[k];
      const fish = fishState[i];
      // Surge: armed on every due tick so attempts never queue; the
      // multiplier holds its seeded window, then decays to the cruise.
      if (Behavior.surgeDue(fish.behavior, simNow)) {
        Behavior.surgeArmed(fish.behavior, simNow, fish.behavior.rng);
        fish.surgeLeft = fish.behavior.surge.hold;
        fish.surge = fish.behavior.surge.mult;
      }
      if (fish.surgeLeft > 0) {
        fish.surgeLeft = Math.max(0, fish.surgeLeft - dt);
        fish.surge = fish.behavior.surge.mult;
      } else if (fish.surge > 1.0001) {
        fish.surge = 1 + (fish.surge - 1) * Math.exp(-dt / 0.3);
      } else {
        fish.surge = 1;
      }
      // A hard shake or a strong push wakes a resting fish; a busy tank
      // never starts a rest.
      if (fish.rest !== null && fish.rest !== undefined && (Swim.restDisturbed(step.school.disturbance) || Swim.restPushed(fish.position, fish.rest, Swim.REST_PUSH_LIMIT))) {
        step.schoolPlan.endRest(fish, 1.0);
        clipChanged = true;
      }
      // Rest owns the fish before school, breach and clip schedule; the
      // schedule re-arms on every attempt so busy frames never pile up.
      if ((fish.rest === null || fish.rest === undefined) && !fish.breach && Swim.restAllowed(step.school.disturbance) && Behavior.restDue(fish.behavior, simNow)) {
        if (step.schoolPlan.startRest(i, fish, walls, halfHeights[i], simNow)) {
          clipChanged = true;
        }
      }
      if (fish.rest !== null && fish.rest !== undefined) {
        if (Swim.restStep(fish, fish.rest, walls, halfHeights[i], dt)) {
          const rv = fish.velocity;
          const restPose = step.poseFor(i);
          restPose.position = fish.position;
          restPose.velocity = rv;
          restPose.yaw = fish.yaw;
          restPose.pitch = fish.pitch;
          restPose.speed = fish.rest.phase === "hold" ? 0 : Math.sqrt(rv.x * rv.x + rv.y * rv.y + rv.z * rv.z);
          continue;
        }
        step.schoolPlan.endRest(fish);
        clipChanged = true;
      }
      const wasBreaching = fish.breach !== null && fish.breach !== undefined;
      // Pre-step snapshot: breachStep flips b.out, so the old value is what
      // tells the Aquarium the crossing happened this tick.
      const breachWasOut = wasBreaching ? fish.breach.out === true : true;
      const breachMaxY = wasBreaching ? fish.breach.maxY : 0;
      const breachT0 = wasBreaching ? fish.breach.t0 : 0;
      const breachEntry = wasBreaching ? fish.breach.logEntry : undefined;
      // Cruise breathing: a slow per-fish sine (period 6-15 s). Speed is
      // never keyed to the clip clock, which wraps into repeated surges.
      const phaseMod = 1 + 0.22 * Math.sin(2 * Math.PI * (simNow / Math.max(4, fish.speedPeriod)) + fish.speedPhase);
      // Cruise x breathing x panic x surge: speed multipliers only, never
      // the heading or the containment.
      Swim.step(fish, fishState, walls, levelY, step.school.waterLevel, step.school.fishSpeed * phaseMod * boost * fish.surge, bodies[i], grid, dt, radii[i], halfHeights[i], step.poseFor(i), true);
      if (wasBreaching && !fish.breach) {
        step.splash(fish.position.x, fish.position.z, walls.surfaceY);
        if (breachEntry !== undefined && breachEntry !== null && breachEntry.dur === 0) {
          breachEntry.apex = breachMaxY - walls.surfaceY;
          breachEntry.dur = now / 1000 - breachT0;
        }
      }
      // A jump resets the yaw history: the landing must not bank on the arc.
      if (wasBreaching || (fish.breach !== null && fish.breach !== undefined)) {
        fish.bankReset = true;
      }
      // Splash exactly once per crossing, on the tick the flag flips.
      if (fish.breach && !breachWasOut && fish.breach.out) {
        step.splash(fish.position.x, fish.position.z, walls.surfaceY);
      }
    }
    // Hard non-overlap pass before any node write: two fish never share the
    // same space (the soft separation alone can be overruled by cohesion).
    Swim.resolveOverlaps(fishState, walls, bodies, radii, halfHeights);
    // Clip rotation + proximity attack (data only, seeded): runs after
    // integration, so a clip event never touches trajectories. Live lengths
    // fall back to the budget until model bounds are valid.
    const liveLengths = step.scratchLiveLengths;
    liveLengths.length = count;
    for (let i = 0; i < count; i++) {
      liveLengths[i] = lengths[i] > 0 ? lengths[i] : budget * 2;
    }
    for (let i = 0; i < fishState.length; i++) {
      const fish = fishState[i];
      const entry = fishPool[i % fishPool.length];
      if (fish.rest !== null && fish.rest !== undefined) {
        continue;
      }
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
    // The O(n^2) pass runs only with a pool attack clip; started attacks
    // still end in tickAttackEnd above.
    if (step.school.poolAttacks) {
      for (let i = 0; i < fishState.length; i++) {
        const a = fishState[i];
        if (a.breach || a.rest) {
          continue;
        }
        for (let j = i + 1; j < fishState.length; j++) {
          const b = fishState[j];
          if (b.breach || b.rest) {
            continue;
          }
          const dx = a.position.x - b.position.x;
          const dy = a.position.y - b.position.y;
          const dz = a.position.z - b.position.z;
          const distance = Math.sqrt(dx * dx + dy * dy + dz * dz);
          if (!Behavior.inAttackRange(distance, liveLengths[i], liveLengths[j])) {
            continue;
          }
          // Only the faster fish may strike.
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
      step.school.clipNames = names;
    }
    // Direct node write: the swim clock IS the render cadence.
    const sceneNodes = step.school.sceneNodes;
    for (let i = 0; i < fishState.length; i++) {
      const node = sceneNodes[i];
      if (!node) {
        continue;
      }
      const fish = fishState[i];
      const entry = fishPool[i % fishPool.length];
      const s = poses[i];
      node.position = fish.position;
      // Quaternion composition, not eulerRotation (fixed order YXZ): yaw
      // about world Y, pitch about the fish's own lateral axis, then the
      // per-species roll.
      const yawDeg = Swim.headingToYawDeg(s.yaw * 180 / Math.PI, entry.axis || "Zp");
      // A rotation about +X maps the model forward (+Z) to (0, -sin, cos),
      // so a positive angle points the nose down; fish.pitch is the climb
      // angle, so the node keeps the same sign.
      const pitchDeg = s.pitch * 180 / Math.PI + (entry.pitchOff || 0);
      // Banking: a turn rolls the body in, driven by the yaw rate; a jump
      // resets the history, so the arc never banks the landing.
      let yawRate = 0;
      if (!fish.bankReset && typeof fish.bankYaw === "number") {
        let delta = yawDeg - fish.bankYaw;
        while (delta > 180) {
          delta -= 360;
        }
        while (delta < -180) {
          delta += 360;
        }
        yawRate = delta / Math.max(1e-3, dt);
      }
      fish.bankYaw = yawDeg;
      fish.bankReset = false;
      const bank = Swim.bankAngle(yawRate);
      const yawQ = step.axisAngle(0, 1, 0, yawDeg);
      const pitchQ = step.axisAngle(1, 0, 0, pitchDeg);
      const rollQ = step.axisAngle(0, 0, 1, (entry.roll || 0) + bank);
      node.rotation = yawQ.times(pitchQ).times(rollQ);
    }
  }
}
