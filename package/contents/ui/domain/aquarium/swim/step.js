/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis Boids single-fish step and whole-school tick.
.import "../../common/geometry/layerGeometry.js" as LayerGeometry
.import "../atlantisSwimState.js" as State
.import "../atlantisSwimWorld.js" as World
.import "./helpers.js" as Helpers
.import "./neighbors.js" as Neighbors
.import "./behaviors.js" as Behaviors

const finiteOr = LayerGeometry.finiteOr;

const DEFAULT_TRAITS = { seek: 1, sep: 1, ali: 1, coh: 1, wall: 1, turn: 1, speed: 1 };

function step(fish, others, walls, levelY, waterLevel, speedMultiplier, bodyLength, grid, dt, radius, halfHeight, out, useSnapshot) {
  // Stride ticks (Interior passes them between swim passes) stay under the
  // shared cap; the clamp guards a suspended compositor.
  const h = State.clamp(finiteOr(dt) === null ? 1 / 62.5 : dt, 0.001, State.SIM_DT_MAX);
  const ticks = h * 62.5;
  const pose = out === null || out === undefined ? {} : out;
  const spd = finiteOr(speedMultiplier) === null ? 1 : speedMultiplier;
  const body = finiteOr(bodyLength) === null ? 0 : bodyLength;
  // Optional real extents: the radius drives the wall margin and halfHeight the
  // vertical clamp (undefined keeps the body-only rule).
  const rad = finiteOr(radius);
  const traits = fish.traits === null || fish.traits === undefined ? DEFAULT_TRAITS : fish.traits;
  // The speed trait widens the band by +/-20 %; the clamp keeps that spread
  // instead of flattening the extremes.
  const cruise = State.clamp(fish.speed, State.MIN_SPEED * State.TRAIT_MIN, State.MAX_SPEED * State.TRAIT_MAX) * spd;
  // Neighbour range in BODY lengths, never a fraction of the tank: a tank-wide
  // perception collapses the school into one drifting blob.
  const perception = Math.max(State.PERCEPTION_RADIUS, body * 2.5);
  const minDist = Math.max(State.MIN_DISTANCE, body * 1.4);

  // Breach owns the trajectory while it lasts.
  if (fish.breach !== null && fish.breach !== undefined) {
    const surface = finiteOr(walls.surfaceY) === null ? 0 : walls.surfaceY;
    const top = finiteOr(walls.topY) === null ? surface + 200 : walls.topY;
    if (World.breachStep(fish, h, surface, top, walls, body, rad, halfHeight)) {
      return Behaviors.poseInto(pose, fish);
    }
  }

  // 1. Neighbours: one pool scan fills every accumulator; with useSnapshot
  // after beginTick() the poses are the pre-tick ones (Jacobi update).
  const pool = grid ? World.gridNeighbors(grid, fish.position, perception) : (others === null || others === undefined ? [] : others);
  Neighbors.scanNeighbors(fish, pool, minDist, perception, Neighbors.snapshotFor(useSnapshot));

  // 2. Wander target, redrawn on expiry or arrival: the seek term holds one
  // heading for seconds, which is what reads as a straight run.
  const margin = Math.max(6, rad !== null ? rad : body * 0.55);
  const limit = Helpers.targetLimit(walls, margin);
  let seekX = 0;
  let seekZ = 0;
  let targetDist = 0;
  if (limit > 0) {
    if (fish.target === null || fish.target === undefined) {
      Helpers.retarget(fish, walls, limit);
    }
    fish.targetTtl -= h;
    seekX = fish.target.x - fish.position.x;
    seekZ = fish.target.z - fish.position.z;
    targetDist = Math.sqrt(seekX * seekX + seekZ * seekZ);
    if (!(fish.targetTtl > 0) || targetDist < State.TARGET_ARRIVE * limit) {
      Helpers.retarget(fish, walls, limit);
      seekX = fish.target.x - fish.position.x;
      seekZ = fish.target.z - fish.position.z;
      targetDist = Math.sqrt(seekX * seekX + seekZ * seekZ);
    }
  }
  // School terms fade while the leg is long, so fish seeking different legs
  // never drag each other into a blob.
  const schoolGain = State.clamp(1 - targetDist / (State.SCHOOL_FADE * Math.max(1, limit)), 0, 1);

  // 3. Weighted behaviours -> one desired direction.
  const scan = Neighbors.scan;
  const dir = { x: 0, y: 0, z: 0 };
  // Separation: away from every close neighbour, scaled by the crowd factor.
  const crowd = State.clamp(scan.crowd, 0, 1);
  Helpers.addNormalized(dir, scan.sx, scan.sy, scan.sz, State.SEP_WEIGHT * traits.sep * crowd);
  // Seek: the dominant term; one persistent heading is what makes a fish cross
  // the tank instead of milling around.
  if (targetDist > 1e-6) {
    Helpers.addNormalized(dir, seekX, 0, seekZ, State.SEEK_WEIGHT * traits.seek);
  }
  // School mode above SCHOOL_MIN_FISH: same-species members share speed and
  // heading and group tighter.
  const total = others !== null && others !== undefined ? others.length : 0;
  const schooling = total > State.SCHOOL_MIN_FISH;
  if (schooling && scan.species > 0 && (scan.vxSum !== 0 || scan.vzSum !== 0)) {
    const heading = Math.sqrt(scan.vxSum * scan.vxSum + scan.vzSum * scan.vzSum);
    dir.x += scan.vxSum / heading * State.ALI_WEIGHT * traits.ali * State.SCHOOL_ALIGN_BOOST * schoolGain;
    dir.z += scan.vzSum / heading * State.ALI_WEIGHT * traits.ali * State.SCHOOL_ALIGN_BOOST * schoolGain;
    const blend = 1 - Math.exp(-State.SCHOOL_SPEED_BLEND * h);
    fish.speed += (scan.speedSum / scan.species - fish.speed) * blend;
  }
  // Alignment: the average heading of the selected TOP_K (scan.ax/ay/az).
  if (scan.weight > 0) {
    Helpers.addNormalized(dir, scan.ax, scan.ay, scan.az, State.ALI_WEIGHT * traits.ali * schoolGain);
  }
  // Cohesion: a nudge toward the centroid only when the school is sparse
  // (beyond COH_DEAD_ZONE body lengths), so neighbours never collapse.
  if (crowd < 0.5 && scan.count > 0) {
    const cx = scan.cx / scan.count - fish.position.x;
    const cy = scan.cy / scan.count - fish.position.y;
    const cz = scan.cz / scan.count - fish.position.z;
    const d = Math.sqrt(cx * cx + cy * cy + cz * cz);
    const dead = State.COH_DEAD_ZONE * Math.max(1, body);
    if (d > dead) {
      const w = State.clamp((d - dead) / Math.max(1, perception - dead), 0, 1);
      Helpers.addNormalized(dir, cx, cy, cz, State.COH_WEIGHT * traits.coh * w * schoolGain);
      if (schooling) {
        Helpers.addNormalized(dir, cx, cy, cz, State.COH_WEIGHT * traits.coh * (State.SCHOOL_COH_BOOST - 1) * schoolGain);
      }
    }
  }
  Behaviors.wallRepulsion(fish, walls, body, dir, rad, State.WALL_WEIGHT * traits.wall);
  Behaviors.tangentBehaviour(fish, walls, dir, State.TANGENT_WEIGHT * traits.wall);
  Behaviors.verticalEnvelope(fish, walls, body, dir);

  // 4. One unit direction: the seek is horizontal, so the leg is level and the
  // clamp below keeps the vertical share small.
  let dx = dir.x;
  let dy = dir.y;
  let dz = dir.z;
  const dlen = Math.sqrt(dx * dx + dy * dy + dz * dz);
  if (dlen > 1e-9) {
    dx /= dlen;
    dy /= dlen;
    dz /= dlen;
  } else {
    // No behaviour: keep the current heading (never a zero direction, never
    // a parked fish).
    const v = State.unit(fish.velocity.x, fish.velocity.y, fish.velocity.z);
    const hasV = v.x !== 0 || v.y !== 0 || v.z !== 0;
    dx = hasV ? v.x : Math.cos(fish.yaw);
    dy = hasV ? v.y : 0;
    dz = hasV ? v.z : Math.sin(fish.yaw);
  }
  // Vicsek noise: a tiny seeded angular kick (rad) on the desired heading, so
  // two fish never share it exactly and the school cannot fully align.
  const noise = (Helpers.wanderDraw(fish) - 0.5) * 2 * State.HEADING_NOISE;
  const noiseCos = Math.cos(noise);
  const noiseSin = Math.sin(noise);
  const noiseX = dx * noiseCos - dz * noiseSin;
  dz = dx * noiseSin + dz * noiseCos;
  dx = noiseX;

  // Post-jump line: for a couple of seconds the fish keeps the heading it came
  // in with, so the re-entry does not read as a dive plus an instant turn.
  const regain = finiteOr(fish.regain);
  if (regain !== null && regain > 0) {
    fish.regain = Math.max(0, regain - h);
    const line = State.unit(fish.velocity.x, fish.velocity.y, fish.velocity.z);
    if (line.x !== 0 || line.y !== 0 || line.z !== 0) {
      dx = line.x;
      dy = line.y;
      dz = line.z;
    }
  }

  // 5. Steer the velocity toward the desired direction, then pin the speed.
  const k = 1 - Math.exp(-State.STEER_RATE * h);
  fish.velocity.x += (dx * cruise - fish.velocity.x) * k;
  fish.velocity.y += (dy * cruise - fish.velocity.y) * k;
  fish.velocity.z += (dz * cruise - fish.velocity.z) * k;
  const vlen = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.y * fish.velocity.y + fish.velocity.z * fish.velocity.z);
  if (vlen > 1e-9) {
    fish.velocity.x *= cruise / vlen;
    fish.velocity.y *= cruise / vlen;
    fish.velocity.z *= cruise / vlen;
  } else {
    fish.velocity = Qt.vector3d(dx * cruise, dy * cruise, dz * cruise);
  }
  // Vertical share cap: |pitch| <= ~7 deg, xz rescaled to keep the speed.
  const vyMax = cruise * State.VERTICAL_SHARE;
  if (Math.abs(fish.velocity.y) > vyMax) {
    // Rebuild at the same speed with y capped: a purely vertical velocity has
    // no xz to rescale, so it takes the fish's own heading.
    const sign = fish.velocity.y > 0 ? 1 : -1;
    const horiz = Math.sqrt(Math.max(0, cruise * cruise - vyMax * vyMax));
    const xz = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z);
    if (xz < 1e-6) {
      fish.velocity.x = Math.cos(fish.yaw) * horiz;
      fish.velocity.z = Math.sin(fish.yaw) * horiz;
    } else {
      fish.velocity.x *= horiz / xz;
      fish.velocity.z *= horiz / xz;
    }
    fish.velocity.y = sign * vyMax;
  }

  // 6. Pose: turn-limited yaw/pitch chase of the velocity; the turn trait
  // spreads equal headings over slightly different arcs.
  const turn = State.TURN_RATE[fish.species] * traits.turn * h;
  const desiredYaw = Math.atan2(fish.velocity.z, fish.velocity.x);
  let dyaw = desiredYaw - fish.yaw;
  while (dyaw > Math.PI) dyaw -= 2 * Math.PI;
  while (dyaw < -Math.PI) dyaw += 2 * Math.PI;
  fish.yaw += State.clamp(dyaw, -turn, turn);
  // Nose near horizontal: the tail animation is horizontal, the dead zone kills
  // per-tick jitter and PITCH_LIMIT caps cruising; regain opens the limit.
  const pitchLimit = regain !== null && regain > 0 ? State.PITCH_LIMIT * 4 : State.PITCH_LIMIT;
  const climb = cruise > 1e-9 ? -Math.asin(State.clamp(fish.velocity.y / cruise, -1, 1)) : 0;
  const desiredPitch = Math.abs(climb) < 0.035 ? 0 : State.clamp(climb, -pitchLimit, pitchLimit);
  const pitchBlend = 1 - Math.exp(-State.PITCH_RATE * h);
  fish.pitch += State.clamp((desiredPitch - fish.pitch) * pitchBlend, -turn, turn);
  fish.pitch = State.clamp(fish.pitch, -pitchLimit, pitchLimit);

  // 7. Integrate and contain.
  fish.position.x += fish.velocity.x * ticks;
  fish.position.y += fish.velocity.y * ticks;
  fish.position.z += fish.velocity.z * ticks;
  const preY = fish.position.y;
  World.clampPositionInPlace(fish.position, walls, finiteOr(levelY) === null ? 0 : levelY, body, rad, halfHeight);
  if (Math.abs(fish.position.y - preY) > 1e-6) {
    fish.velocity.y = 0;
  }
  return Behaviors.poseInto(pose, fish);
}

// Whole-school tick: beginTick(), then step every fish against that snapshot.
// Aquarium interleaves rest/breach itself with beginTick() + step(..., true).
function stepAll(pool, walls, levelY, waterLevel, speedMultiplier, bodies, grid, dt, radii, halfHeights, poses) {
  const order = Neighbors.beginTick(pool);
  const n = pool ? pool.length : 0;
  for (let k = 0; k < n; k++) {
    const i = order[k];
    step(pool[i], pool, walls, levelY, waterLevel, speedMultiplier,
         bodies ? bodies[i] : 0, grid, dt,
         radii ? radii[i] : undefined,
         halfHeights ? halfHeights[i] : undefined,
         poses ? poses[i] : undefined, true);
  }
  return order;
}
