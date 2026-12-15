/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis Boids steering helpers: normalized add, wander draw, target leg.
.import "../../common/geometry/layerGeometry.js" as LayerGeometry
.import "../atlantisSwimState.js" as State

const finiteOr = LayerGeometry.finiteOr;

// addNormalized: unit(x, y, z) added to out at a weight, without a temporary.
function addNormalized(out, x, y, z, weight) {
  const len = Math.sqrt(x * x + y * y + z * z);
  if (!(len > 1e-9)) {
    return;
  }
  out.x += x / len * weight;
  out.y += y / len * weight;
  out.z += z / len * weight;
}

// Seeded draw owned by the fish: retargeting is deterministic and independent
// of how many other fish stepped first.
function wanderDraw(fish) {
  fish.wanderState = (fish.wanderState * 1103515245 + 12345) & 0x7fffffff;
  return fish.wanderState / 0x80000000;
}

// Reachable radius inside the footprint at a body margin: the limit
// clampPosition enforces, so a target is never behind the glass.
function targetLimit(walls, margin) {
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 100 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 100 : walls.halfZ;
    return Math.max(0, Math.min(hx - Math.max(hx * 0.1, margin), hz - Math.max(hz * 0.1, margin)));
  }
  const outer = finiteOr(walls.cylinder === true ? walls.radius : walls.apothem);
  return Math.max(0, (outer === null ? 0 : outer) - margin);
}

// New leg: a point near the far rim on the opposite bearing, plus a small
// seeded offset so the run passes near the centre and samples both quadrants.
function retarget(fish, walls, limit) {
  const px = fish.position.x;
  const pz = fish.position.z;
  const rho = Math.sqrt(px * px + pz * pz);
  const bearing = rho > 1e-3 ? Math.atan2(pz, px) : 2 * Math.PI * wanderDraw(fish);
  const side = -(fish.wanderFlip === undefined ? 1 : fish.wanderFlip);
  fish.wanderFlip = side;
  const ang = bearing + Math.PI + side * (0.1 + (State.TARGET_SPREAD - 0.1) * wanderDraw(fish));
  const rad = limit * (State.TARGET_RADIUS_MIN + (State.TARGET_RADIUS_MAX - State.TARGET_RADIUS_MIN) * wanderDraw(fish));
  fish.target = { x: Math.cos(ang) * rad, z: Math.sin(ang) * rad };
  // Exponential inter-decision time from the fish's own draw, so no two legs
  // expire together.
  fish.targetTtl = State.clamp(-Math.log(1 - wanderDraw(fish)) * State.TARGET_MEAN_SECONDS, State.TARGET_TTL_MIN, State.TARGET_TTL_MAX);
}
